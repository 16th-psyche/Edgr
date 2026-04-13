import Foundation
import CoreGraphics

// =============================================================================
// EdgeDetector — Pure logic for trackpad edge detection
// =============================================================================
//
// Stateless utility that determines if a touch position falls within
// a configured edge zone. Supports "Bottom Quarter Mode" where gestures
// are only registered if the initial touch y-coordinate < 0.25.
//

final class EdgeDetector: Sendable {

    // MARK: - Edge Detection

    /// Detect which edge (if any) a touch position falls within.
    ///
    /// - Parameters:
    ///   - position: Normalized touch position (0,0) to (1,1).
    ///   - bottomQuarterMode: If true, only detect edges when y < 0.25.
    /// - Returns: The detected edge, or nil if not in an edge zone.
    func detectEdge(at position: CGPoint, bottomQuarterMode: Bool) -> Edge? {
        // Bottom Quarter Mode: reject touches above y = 0.25
        if bottomQuarterMode && !TouchZone.bottomQuarter.contains(position) {
            return nil
        }

        if TouchZone.leftEdge.contains(position) {
            return .left
        }

        if TouchZone.rightEdge.contains(position) {
            return .right
        }

        return nil
    }

    /// Detect edge with custom thresholds (for user-configurable sensitivity).
    ///
    /// - Parameters:
    ///   - position: Normalized touch position.
    ///   - leftThreshold: Width of the left edge zone (default: 0.05).
    ///   - rightThreshold: Width of the right edge zone (default: 0.05).
    ///   - bottomQuarterMode: If true, constrain to bottom quarter.
    /// - Returns: The detected edge, or nil.
    func detectEdge(
        at position: CGPoint,
        leftThreshold: CGFloat = 0.05,
        rightThreshold: CGFloat = 0.05,
        bottomQuarterMode: Bool
    ) -> Edge? {
        if bottomQuarterMode && !TouchZone.bottomQuarter.contains(position) {
            return nil
        }

        let leftZone = TouchZone.customLeftEdge(threshold: leftThreshold)
        let rightZone = TouchZone.customRightEdge(threshold: rightThreshold)

        if leftZone.contains(position) {
            return .left
        }
        if rightZone.contains(position) {
            return .right
        }

        return nil
    }

    // MARK: - Delta Calculation

    /// Calculate the number of discrete hardware steps from a vertical delta.
    ///
    /// - Parameters:
    ///   - delta: The normalized vertical movement since last frame.
    ///   - stepSize: Size of one step in normalized units. Default 0.04 (~25 steps full range).
    /// - Returns: Number of steps (positive = up/increase, zero = no change).
    func calculateSteps(from delta: CGFloat, stepSize: CGFloat = 0.04) -> Int {
        return Int(delta / stepSize)
    }
}
