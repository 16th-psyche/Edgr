import Foundation

// =============================================================================
// HardwareController Protocol
// =============================================================================
//
// Abstraction for system hardware controls (volume, brightness).
// Designed for extensibility — implement this protocol to add DDC support
// for external monitors without modifying the gesture engine.
//
// Future implementations:
//   - DDCBrightnessController: Controls external monitors via DDC/CI
//   - CoreAudioVolumeController: Programmatic volume without HUD
//   - KeyboardBacklightController: NX_KEYTYPE_ILLUMINATION support
//

/// Type of system control managed by a hardware controller.
enum ControlType: String, Sendable, CaseIterable {
    case volume
    case brightness
}

/// Protocol for hardware controllers that adjust system settings.
///
/// All methods are async to support implementations that require
/// hardware communication (e.g., DDC/CI over I²C bus for external monitors).
protocol HardwareController: AnyObject, Sendable {
    /// The type of control this hardware controller manages.
    var controlType: ControlType { get }

    /// Increment the control value by the specified number of steps.
    /// Each step typically corresponds to 1/16th of the full range.
    func increment(by steps: Int) async

    /// Decrement the control value by the specified number of steps.
    func decrement(by steps: Int) async

    /// Get the current level as a float from 0.0 to 1.0.
    /// Returns nil if the level cannot be determined.
    func getCurrentLevel() async -> Float?
}
