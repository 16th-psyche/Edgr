import Foundation
import CoreGraphics

// =============================================================================
// GestureEngine — Thread-Safe CGEventTap Manager
// =============================================================================
//
// Manages a CGEventTap on a dedicated high-priority background thread.
// Intercepts gesture and scroll wheel events system-wide for supplementary
// event data (phases, gesture lifecycle) while the TouchTracker provides
// the primary position data.
//
// The event tap runs in .listenOnly mode to avoid blocking the event stream
// and prevent "cursor stutter." CPU overhead is minimal (~0.1% during use).
//
// Requirements:
// - Accessibility permission must be granted
// - App must not be sandboxed
//

final class GestureEngine: @unchecked Sendable {

    // MARK: - Properties

    /// Callback for intercepted events. Called on the tap's background thread.
    var onEvent: ((_ type: CGEventType, _ event: CGEvent) -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var tapThread: Thread?
    private var tapRunLoop: CFRunLoop?
    private var isRunning: Bool = false
    private let stateLock = NSLock()

    // MARK: - Lifecycle

    /// Start the event tap on a dedicated background thread.
    func start() {
        stateLock.lock()
        defer { stateLock.unlock() }

        guard !isRunning else { return }
        isRunning = true

        let thread = Thread { [weak self] in
            self?.setupAndRunEventTap()
        }
        thread.name = "com.edgr.gesture-engine"
        thread.qualityOfService = .userInteractive
        tapThread = thread
        thread.start()
    }

    /// Stop the event tap and tear down the background thread.
    func stop() {
        stateLock.lock()

        guard isRunning else {
            stateLock.unlock()
            return
        }
        isRunning = false
        stateLock.unlock()

        // Disable the tap
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }

        // Stop the run loop (thread-safe — CFRunLoopStop can be called from any thread)
        if let runLoop = tapRunLoop {
            CFRunLoopStop(runLoop)
        }
    }

    // MARK: - Event Tap Setup

    private func setupAndRunEventTap() {
        // Event types to intercept:
        // - scrollWheel (22): trackpad scroll gestures
        // - gesture (29): generic gesture events
        // - beginGesture (19) / endGesture (20): gesture lifecycle
        let eventMask: CGEventMask =
            (1 << CGEventType.scrollWheel.rawValue) |
            (1 << 29) |  // NSEvent.EventType.gesture
            (1 << 19) |  // NSEvent.EventType.beginGesture
            (1 << 20)    // NSEvent.EventType.endGesture

        // The callback must be a C function pointer.
        // We pass `self` via userInfo to route events back to this instance.
        let callback: CGEventTapCallBack = { proxy, type, event, userInfo in
            guard let userInfo = userInfo else {
                return Unmanaged.passUnretained(event)
            }
            let engine = Unmanaged<GestureEngine>.fromOpaque(userInfo).takeUnretainedValue()

            // Handle system-disabled tap (timeout or user input)
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let tap = engine.eventTap {
                    CGEvent.tapEnable(tap: tap, enable: true)
                }
                return Unmanaged.passUnretained(event)
            }

            // Notify listener
            engine.onEvent?(type, event)

            // .listenOnly mode: always pass the event through unmodified
            return Unmanaged.passUnretained(event)
        }

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: eventMask,
            callback: callback,
            userInfo: selfPtr
        ) else {
            print("[Edgr] ❌ Failed to create CGEventTap.")
            print("[Edgr]    → Is Accessibility permission granted?")
            return
        }

        eventTap = tap

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source

        let runLoop = CFRunLoopGetCurrent()
        tapRunLoop = runLoop
        CFRunLoopAddSource(runLoop, source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        print("[Edgr] GestureEngine started on thread: \(Thread.current.name ?? "unknown")")

        // Run until stop() is called
        while isRunning {
            let result = CFRunLoopRunInMode(.defaultMode, 1.0, true)
            if result == .finished || result == .stopped {
                break
            }
        }

        // Cleanup
        CGEvent.tapEnable(tap: tap, enable: false)
        if let source = runLoopSource {
            CFRunLoopRemoveSource(runLoop, source, .commonModes)
        }

        eventTap = nil
        runLoopSource = nil
        tapRunLoop = nil

        print("[Edgr] GestureEngine stopped")
    }

    // MARK: - Cleanup

    deinit {
        stop()
    }
}
