import Foundation
import CoreGraphics

// =============================================================================
// TouchZone — Normalized trackpad coordinate geometry
// =============================================================================

/// Represents a rectangular region on the trackpad in normalized coordinates.
/// The trackpad coordinate space runs from (0,0) at bottom-left to (1,1) at top-right.
struct TouchZone: Sendable {
    let origin: CGPoint
    let size: CGSize

    /// The zone as a CGRect for containment tests.
    var rect: CGRect {
        CGRect(origin: origin, size: size)
    }

    /// Returns true if the given normalized point falls within this zone.
    func contains(_ point: CGPoint) -> Bool {
        rect.contains(point)
    }

    // MARK: - Predefined Zones

    /// Left edge: x ∈ [0.0, 0.05) — mapped to Brightness control.
    static let leftEdge = TouchZone(
        origin: .zero,
        size: CGSize(width: 0.05, height: 1.0)
    )

    /// Right edge: x ∈ (0.95, 1.0] — mapped to Volume control.
    static let rightEdge = TouchZone(
        origin: CGPoint(x: 0.95, y: 0),
        size: CGSize(width: 0.05, height: 1.0)
    )

    /// Bottom quarter: y ∈ [0.0, 0.25) — activation constraint.
    static let bottomQuarter = TouchZone(
        origin: .zero,
        size: CGSize(width: 1.0, height: 0.25)
    )

    // MARK: - Custom Zones

    /// Creates a left-edge zone with a custom threshold width.
    static func customLeftEdge(threshold: CGFloat) -> TouchZone {
        TouchZone(origin: .zero, size: CGSize(width: threshold, height: 1.0))
    }

    /// Creates a right-edge zone with a custom threshold width.
    static func customRightEdge(threshold: CGFloat) -> TouchZone {
        TouchZone(
            origin: CGPoint(x: 1.0 - threshold, y: 0),
            size: CGSize(width: threshold, height: 1.0)
        )
    }
}
