import Foundation
import Cocoa

// =============================================================================
// TypingSuppressor — Prevents accidental edge slides while typing
// =============================================================================
//
// Listens for global keyDown events and sets a suppression flag.
// The flag auto-resets 500ms after the last keypress (debounced).
// The SlidingCoordinator checks this flag before processing edge slides.
//

final class TypingSuppressor: @unchecked Sendable {

    /// Whether typing suppression is currently active (a key was pressed within the last 500ms).
    var isActive: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _isActive
    }

    private let lock = NSLock()
    private var _isActive: Bool = false

    private var monitor: Any?
    private var resetWorkItem: DispatchWorkItem?

    /// Debounce interval in seconds. The suppression flag stays active
    /// for this duration after the last keypress.
    private let debounceInterval: TimeInterval = 0.5

    // MARK: - Lifecycle

    /// Start listening for global keyDown events.
    func start() {
        guard monitor == nil else { return }

        monitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] _ in
            self?.handleKeyDown()
        }

        print("[Edgr] TypingSuppressor started")
    }

    /// Stop listening and reset state.
    func stop() {
        if let monitor = monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        resetWorkItem?.cancel()
        resetWorkItem = nil

        lock.lock()
        _isActive = false
        lock.unlock()

        print("[Edgr] TypingSuppressor stopped")
    }

    // MARK: - Key Handling

    private func handleKeyDown() {
        // Set the suppression flag
        lock.lock()
        _isActive = true
        lock.unlock()

        // Cancel any pending reset
        resetWorkItem?.cancel()

        // Schedule a new debounced reset
        let workItem = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.lock.lock()
            self._isActive = false
            self.lock.unlock()
        }
        resetWorkItem = workItem
        DispatchQueue.global(qos: .utility).asyncAfter(
            deadline: .now() + debounceInterval,
            execute: workItem
        )
    }

    // MARK: - Cleanup

    deinit {
        stop()
    }
}
