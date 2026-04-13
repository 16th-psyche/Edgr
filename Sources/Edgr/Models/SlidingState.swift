import Foundation
import CoreGraphics

// =============================================================================
// SlidingState — Gesture lifecycle state machine
// =============================================================================

/// The edge being interacted with.
enum Edge: String, Sendable, CaseIterable {
    case left   // Brightness
    case right  // Volume
}

/// Direction of an edge slide.
enum SlideDirection: Sendable {
    case up    // Increase value
    case down  // Decrease value
}

/// State machine for the gesture lifecycle.
///
/// Transitions:
/// ```
///   idle → tracking → sliding → idle
///     ↑                  ↓
///     └──── cooldown ←───┘
/// ```
enum SlidingState: Sendable {
    /// No active gesture. Waiting for a touch in an edge zone.
    case idle

    /// Touch detected in an edge zone, waiting for vertical movement to confirm intent.
    case tracking(edge: Edge, initialPosition: CGPoint)

    /// Active slide in progress — hardware control is being adjusted.
    case sliding(edge: Edge, lastY: CGFloat, accumulatedDelta: CGFloat)

    /// Brief cooldown after slide ends to prevent immediate re-triggering.
    case cooldown

    /// Whether a slide is actively in progress.
    var isSliding: Bool {
        if case .sliding = self { return true }
        return false
    }

    /// The current edge, if any.
    var currentEdge: Edge? {
        switch self {
        case .tracking(let edge, _), .sliding(let edge, _, _):
            return edge
        default:
            return nil
        }
    }
}

// =============================================================================
// EdgeSlideEvent — Event data emitted during an active slide
// =============================================================================

/// Describes a frame of edge-slide interaction for the hardware controller.
struct EdgeSlideEvent: Sendable {
    /// Which edge is being slid.
    let edge: Edge

    /// Direction of the slide (up = increase, down = decrease).
    let direction: SlideDirection

    /// Normalized vertical delta for this frame.
    let delta: CGFloat

    /// Total accumulated delta since the slide began.
    let accumulatedDelta: CGFloat

    /// Number of discrete hardware steps to apply this frame.
    let steps: Int
}

// =============================================================================
// TouchPoint — A single finger contact on the trackpad
// =============================================================================

/// Represents one touch contact with normalized coordinates.
struct TouchPoint: Sendable {
    let id: Int32
    let x: CGFloat
    let y: CGFloat
    let state: TouchState
    let timestamp: TimeInterval

    /// Convenience accessor for the 2D position.
    var position: CGPoint {
        CGPoint(x: x, y: y)
    }
}

/// Simplified touch contact states derived from MultitouchSupport.
enum TouchState: Int32, Sendable {
    case notTracking = 1
    case starting    = 2
    case hovering    = 3
    case touching    = 4
    case lifting     = 5
    case invalid     = 6

    /// Whether the finger is actively contacting the trackpad surface.
    var isActive: Bool {
        self == .touching || self == .starting
    }
}
