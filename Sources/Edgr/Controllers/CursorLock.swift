import Foundation
import CoreGraphics

// =============================================================================
// CursorLock — Freezes the mouse cursor during active edge slides
// =============================================================================

/// Manages cursor lock during active edge slides using
/// `CGAssociateMouseAndMouseCursorPosition`.
///
/// Features:
/// - Reference-counted lock/unlock for nested call safety
/// - Safety timeout auto-unlock to prevent stuck cursors
/// - Force-unlock for emergency cleanup
final class CursorLock: @unchecked Sendable {
    private let lock = NSLock()
    private var lockCount: Int = 0
    private var safetyTimer: DispatchWorkItem?

    /// Maximum duration (seconds) before automatic safety unlock.
    private let safetyTimeout: TimeInterval = 5.0

    /// Whether the cursor is currently locked.
    var isLocked: Bool {
        lock.lock()
        defer { lock.unlock() }
        return lockCount > 0
    }

    /// Lock the cursor in place. Reference-counted — safe to call multiple times.
    func lockCursor() {
        lock.lock()
        defer { lock.unlock() }

        lockCount += 1
        if lockCount == 1 {
            CGAssociateMouseAndMouseCursorPosition(boolean_t(0))
            startSafetyTimer()
        }
    }

    /// Unlock the cursor. Must be called once for each corresponding `lockCursor()` call.
    func unlockCursor() {
        lock.lock()
        defer { lock.unlock() }

        lockCount = max(0, lockCount - 1)
        if lockCount == 0 {
            CGAssociateMouseAndMouseCursorPosition(boolean_t(1))
            cancelSafetyTimer()
        }
    }

    /// Force-unlock regardless of reference count. Use for emergency/cleanup scenarios.
    func forceUnlock() {
        lock.lock()
        defer { lock.unlock() }

        lockCount = 0
        CGAssociateMouseAndMouseCursorPosition(boolean_t(1))
        cancelSafetyTimer()
    }

    // MARK: - Safety Timer

    /// Starts a safety timer that force-unlocks after `safetyTimeout` seconds.
    /// Prevents the cursor from getting permanently stuck if `unlockCursor()` is never called.
    private func startSafetyTimer() {
        cancelSafetyTimer()
        let work = DispatchWorkItem { [weak self] in
            print("[Edgr] ⚠️  Safety timeout: force-unlocking cursor")
            self?.forceUnlock()
        }
        safetyTimer = work
        DispatchQueue.global(qos: .utility).asyncAfter(
            deadline: .now() + safetyTimeout,
            execute: work
        )
    }

    private func cancelSafetyTimer() {
        safetyTimer?.cancel()
        safetyTimer = nil
    }

    deinit {
        forceUnlock()
    }
}
