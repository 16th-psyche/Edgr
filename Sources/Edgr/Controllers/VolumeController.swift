import Foundation
import Cocoa
import CoreGraphics
import CMultitouch

// =============================================================================
// VolumeController — System volume control via simulated media keys
// =============================================================================

/// Controls system volume by simulating NX_KEYTYPE_SOUND_UP/DOWN key events.
/// This triggers the native macOS volume HUD (bezel overlay).
final class VolumeController: HardwareController, @unchecked Sendable {
    let controlType: ControlType = .volume

    /// Delay between consecutive key events to allow the system to process each one.
    private let interStepDelay: UInt64 = 10_000_000 // 10ms in nanoseconds

    func increment(by steps: Int) async {
        for i in 0..<steps {
            sendMediaKey(keyType: NX_KEYTYPE_SOUND_UP)
            if i < steps - 1 {
                try? await Task.sleep(nanoseconds: interStepDelay)
            }
        }
    }

    func decrement(by steps: Int) async {
        for i in 0..<steps {
            sendMediaKey(keyType: NX_KEYTYPE_SOUND_DOWN)
            if i < steps - 1 {
                try? await Task.sleep(nanoseconds: interStepDelay)
            }
        }
    }

    func getCurrentLevel() async -> Float? {
        // Future: Use CoreAudio to query current system volume
        // For now, we rely on the native HUD to show the level
        return nil
    }

    // MARK: - Private

    /// Simulates a media key press (down + up) to trigger the system HUD.
    private func sendMediaKey(keyType: Int32) {
        // Construct key-down event
        let keyDown = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: NSEvent.ModifierFlags(rawValue: 0xa00),
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: 8,  // System-defined media key subtype
            data1: Int(keyType) << 16 | Int(NX_KEY_DATA_DOWN),
            data2: -1
        )

        // Construct key-up event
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

        // Post events at the HID event tap level
        keyDown?.cgEvent?.post(tap: .cghidEventTap)
        keyUp?.cgEvent?.post(tap: .cghidEventTap)
    }
}
