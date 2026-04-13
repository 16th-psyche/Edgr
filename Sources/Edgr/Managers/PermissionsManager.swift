import Foundation
import Cocoa
import Combine

// =============================================================================
// PermissionsManager — Accessibility permission check & guidance
// =============================================================================
//
// Checks for Accessibility (Privacy - Accessibility) permission which
// is required for:
//   - CGEventTap creation
//   - Global event monitoring
//   - Simulating system key events
//
// Provides user guidance when the app is not trusted.
//

final class PermissionsManager: ObservableObject {

    /// Whether Accessibility permission has been granted.
    @Published var isAccessibilityGranted: Bool = false

    private var pollTimer: Timer?

    // MARK: - Init

    init() {
        // Check synchronously on init
        isAccessibilityGranted = AXIsProcessTrusted()
        // If not yet granted, start polling immediately
        if !isAccessibilityGranted {
            startPolling()
        }
    }

    // MARK: - Permission Checks

    /// Check current Accessibility permission status.
    /// Check current Accessibility permission status.
    /// Updates the published property on the main thread.
    @discardableResult
    func checkAccessibility() -> Bool {
        let trusted = AXIsProcessTrusted()
        if Thread.isMainThread {
            isAccessibilityGranted = trusted
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.isAccessibilityGranted = trusted
            }
        }
        return trusted
    }

    /// Request Accessibility permission with a system prompt.
    /// Opens the system dialog that guides the user to System Settings.
    func requestAccessibility() {
        let options = [
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
        ] as CFDictionary
        AXIsProcessTrustedWithOptions(options)

        // Start polling to detect when permission is granted
        startPolling()
    }

    /// Open System Settings directly to the Accessibility pane.
    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Polling

    /// Poll for permission changes every second.
    /// Automatically stops when permission is granted.
    func startPolling() {
        stopPolling()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let granted = self.checkAccessibility()
            if granted {
                self.stopPolling()
            }
        }
    }

    func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    // MARK: - Sandboxing Guidance

    /// Returns guidance text about Sandboxing requirements.
    static var sandboxingGuidance: String {
        """
        Edgr requires a non-sandboxed environment to function.

        CGEventTap and MultitouchSupport.framework access are incompatible
        with the macOS App Sandbox. This is standard for system utilities
        like BetterTouchTool, Karabiner Elements, and similar tools.

        For distribution:
        • Direct download: Sign and notarize with Developer ID
        • Cannot be distributed via the Mac App Store

        Required entitlements:
        • com.apple.security.app-sandbox = false
        """
    }

    // MARK: - Cleanup

    deinit {
        stopPolling()
    }
}
