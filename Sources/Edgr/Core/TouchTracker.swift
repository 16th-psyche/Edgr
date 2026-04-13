import Foundation
import CMultitouch

// =============================================================================
// TouchTracker — MultitouchSupport.framework Bridge
// =============================================================================
//
// Dynamically loads the private MultitouchSupport.framework via dlopen
// to receive raw trackpad touch data with normalized coordinates.
//
// This is the primary data source for edge detection. The framework
// provides per-finger position, pressure, and contact geometry at
// the hardware reporting rate (~60-120 Hz on modern trackpads).
//
// Thread Safety: Touch callbacks fire on an internal framework thread.
// The onTouchFrame closure is called on that same thread — callers
// must dispatch to their own queue if needed.
//

// MARK: - Swift Function Pointer Types for MultitouchSupport

/// Callback signature: (device, touches, numTouches, timestamp, frame)
private typealias MTFrameCallback = @convention(c) (
    Int32,
    UnsafeMutablePointer<MTTouch>,
    Int32,
    Double,
    Int32
) -> Void

/// MTDeviceCreateList() -> CFArrayRef
private typealias MTCreateListFn = @convention(c) () -> Unmanaged<CFArray>

/// MTRegisterContactFrameCallback(device, callback)
private typealias MTRegisterFn = @convention(c) (OpaquePointer, MTFrameCallback) -> Void

/// MTUnregisterContactFrameCallback(device, callback)
private typealias MTUnregisterFn = @convention(c) (OpaquePointer, MTFrameCallback) -> Void

/// MTDeviceStart(device, mode) -> int
private typealias MTStartFn = @convention(c) (OpaquePointer, Int32) -> Int32

/// MTDeviceStop(device)
private typealias MTStopFn = @convention(c) (OpaquePointer) -> Void

// MARK: - Global Callback

/// Singleton-routed C callback for MultitouchSupport.
/// MultitouchSupport callbacks don't support userInfo, so we use a static reference.
private let mtGlobalCallback: MTFrameCallback = { _, touches, numTouches, _, _ in
    TouchTracker.activeInstance?.processTouches(touches, count: Int(numTouches))
}

// MARK: - TouchTracker

final class TouchTracker: @unchecked Sendable {

    /// Active instance for C callback routing. Only one tracker should be active at a time.
    fileprivate static weak var activeInstance: TouchTracker?

    /// Called on the MultitouchSupport framework's internal thread with each touch frame.
    var onTouchFrame: (([TouchPoint]) -> Void)?

    /// Whether the MultitouchSupport framework was loaded successfully.
    private(set) var isAvailable: Bool = false

    // Framework handle
    private var frameworkHandle: UnsafeMutableRawPointer?

    // Resolved function pointers
    private var fnCreateList: MTCreateListFn?
    private var fnRegister: MTRegisterFn?
    private var fnUnregister: MTUnregisterFn?
    private var fnStart: MTStartFn?
    private var fnStop: MTStopFn?

    // Active devices
    private var devices: [OpaquePointer] = []

    // State
    private let stateLock = NSLock()
    private var isRunning = false

    // MARK: - Init

    init() {
        isAvailable = loadFramework()
    }

    // MARK: - Framework Loading

    private func loadFramework() -> Bool {
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"

        guard let handle = dlopen(path, RTLD_LAZY) else {
            let err = String(cString: dlerror())
            print("[Edgr] Failed to load MultitouchSupport.framework: \(err)")
            return false
        }
        frameworkHandle = handle

        // Resolve symbols
        guard let symCreateList = dlsym(handle, "MTDeviceCreateList"),
              let symRegister   = dlsym(handle, "MTRegisterContactFrameCallback"),
              let symUnregister = dlsym(handle, "MTUnregisterContactFrameCallback"),
              let symStart      = dlsym(handle, "MTDeviceStart"),
              let symStop       = dlsym(handle, "MTDeviceStop")
        else {
            print("[Edgr] Failed to resolve MultitouchSupport symbols")
            dlclose(handle)
            frameworkHandle = nil
            return false
        }

        fnCreateList = unsafeBitCast(symCreateList, to: MTCreateListFn.self)
        fnRegister   = unsafeBitCast(symRegister,   to: MTRegisterFn.self)
        fnUnregister = unsafeBitCast(symUnregister, to: MTUnregisterFn.self)
        fnStart      = unsafeBitCast(symStart,      to: MTStartFn.self)
        fnStop       = unsafeBitCast(symStop,        to: MTStopFn.self)

        print("[Edgr] MultitouchSupport.framework loaded successfully")
        return true
    }

    // MARK: - Lifecycle

    func start() {
        stateLock.lock()
        defer { stateLock.unlock() }

        guard isAvailable, !isRunning else { return }
        guard let createList = fnCreateList,
              let register = fnRegister,
              let startDevice = fnStart
        else { return }

        TouchTracker.activeInstance = self

        // Enumerate all multitouch devices (built-in trackpad + external)
        let deviceArray = createList().takeRetainedValue()
        let count = CFArrayGetCount(deviceArray)

        for i in 0..<count {
            guard let rawPtr = CFArrayGetValueAtIndex(deviceArray, i) else { continue }
            let device = OpaquePointer(rawPtr)
            devices.append(device)
            register(device, mtGlobalCallback)
            _ = startDevice(device, 0)
        }

        isRunning = true
        print("[Edgr] TouchTracker started with \(devices.count) device(s)")
    }

    func stop() {
        stateLock.lock()
        defer { stateLock.unlock() }

        guard isRunning else { return }

        for device in devices {
            fnUnregister?(device, mtGlobalCallback)
            fnStop?(device)
        }
        devices.removeAll()

        isRunning = false
        TouchTracker.activeInstance = nil
        print("[Edgr] TouchTracker stopped")
    }

    // MARK: - Touch Processing

    /// Called from the global C callback on the framework's internal thread.
    fileprivate func processTouches(_ touches: UnsafeMutablePointer<MTTouch>, count: Int) {
        var points: [TouchPoint] = []
        points.reserveCapacity(count)

        for i in 0..<count {
            let mt = touches[i]
            let state = TouchState(rawValue: mt.state) ?? .invalid
            let point = TouchPoint(
                id: mt.fingerID,
                x: CGFloat(mt.normalized.x),
                y: CGFloat(mt.normalized.y),
                state: state,
                timestamp: mt.timestamp
            )
            points.append(point)
        }

        onTouchFrame?(points)
    }

    // MARK: - Cleanup

    deinit {
        stop()
        if let handle = frameworkHandle {
            dlclose(handle)
        }
    }
}
