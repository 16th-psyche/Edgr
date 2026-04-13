import Foundation
import Cocoa
import CoreGraphics
import CMultitouch

// =============================================================================
// BrightnessController — Display brightness via simulated media keys
// =============================================================================

/// Controls display brightness by simulating NX_KEYTYPE_BRIGHTNESS_UP/DOWN key events.
/// This triggers the native macOS brightness HUD (bezel overlay).
final class BrightnessController: HardwareController, @unchecked Sendable {
    let controlType: ControlType = .brightness

    /// Delay between consecutive key events to allow the system to process each one.
    private let interStepDelay: UInt64 = 10_000_000 // 10ms in nanoseconds

    func increment(by steps: Int) async {
        for i in 0..<steps {
            sendMediaKey(keyType: NX_KEYTYPE_BRIGHTNESS_UP)
            if i < steps - 1 {
                try? await Task.sleep(nanoseconds: interStepDelay)
            }
        }
    }

    func decrement(by steps: Int) async {
        for i in 0..<steps {
            sendMediaKey(keyType: NX_KEYTYPE_BRIGHTNESS_DOWN)
            if i < steps - 1 {
                try? await Task.sleep(nanoseconds: interStepDelay)
            }
        }
    }

    func getCurrentLevel() async -> Float? {
        // Future: Use DisplayServices.framework or IOKit to query brightness
        // For now, we rely on the native HUD to show the level
        return nil
    }

    // MARK: - Private

    /// Simulates a media key press (down + up) to trigger the system HUD.
    private func sendMediaKey(keyType: Int32) {
        let keyDown = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: NSEvent.ModifierFlags(rawValue: 0xa00),
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: 8,
            data1: Int(keyType) << 16 | Int(NX_KEY_DATA_DOWN),
            data2: -1
        )

        let keyUp = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: NSEvent.ModifierFlags(rawValue: 0xb00),
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: 8,
            data1: Int(keyType) << 16 | Int(NX_KEY_DATA_UP),
            data2: -1
        )

        keyDown?.cgEvent?.post(tap: .cghidEventTap)
        keyUp?.cgEvent?.post(tap: .cghidEventTap)
    }
}
