import Foundation
import CoreGraphics
import Combine

// =============================================================================
// SlidingCoordinator — Orchestrates all Edgr components
// =============================================================================
//
// The central coordinator that wires together:
//   - TouchTracker: raw trackpad position data
//   - GestureEngine: CGEventTap for supplementary event data
//   - EdgeDetector: pure edge detection logic
//   - TypingSuppressor: keyDown debounce
//   - CursorLock: pointer freeze during slides
//   - HardwareControllers: volume and brightness via media keys
//
// Threading Model:
//   - TouchTracker callbacks arrive on an internal framework thread
//   - Events are dispatched to processingQueue for serialized gesture logic
//   - UI updates are dispatched to the main thread via DispatchQueue.main
//   - HardwareController calls use Swift async/await
//

final class SlidingCoordinator: ObservableObject, @unchecked Sendable {

    // MARK: - Published State (Main Thread)

    /// Master enable/disable toggle. Modified from UI, read from processing queue.
    @Published var isEnabled: Bool = true
    /// Bottom Quarter Mode — only register edges when initial touch y < 0.25.
    @Published var bottomQuarterMode: Bool = true
    /// Whether a slide is currently in progress.
    @Published var isSliding: Bool = false
    /// The edge currently being slid, if any.
    @Published var currentEdge: Edge? = nil
    /// Accessibility permission status.
    @Published var accessibilityGranted: Bool = false

    // MARK: - Components

    private let touchTracker = TouchTracker()
    private let gestureEngine = GestureEngine()
    private let edgeDetector = EdgeDetector()
    private let typingSuppressor = TypingSuppressor()
    private let cursorLock = CursorLock()
    let permissionsManager = PermissionsManager()

    // Hardware controllers (protocol-typed for extensibility)
    private let volumeController: HardwareController = VolumeController()
    private let brightnessController: HardwareController = BrightnessController()

    // MARK: - Processing State

    /// Dedicated queue for gesture processing. All state machine transitions happen here.
    private let processingQueue = DispatchQueue(
        label: "com.edgr.processing",
        qos: .userInteractive
    )

    /// Current gesture state — only accessed on processingQueue.
    private var slidingState: SlidingState = .idle

    /// Rate limiter — minimum interval between hardware control steps.
    private var lastStepTime: TimeInterval = 0
    private let minStepInterval: TimeInterval = 0.05 // 50ms = max 20 steps/sec

    /// Accumulated fractional steps (for smooth sub-step deltas).
    private var fractionalSteps: CGFloat = 0

    // Observation
    private var permissionsCancellable: AnyCancellable?

    // MARK: - Init

    init() {
        // Observe permission changes
        permissionsCancellable = permissionsManager.$isAccessibilityGranted
            .receive(on: DispatchQueue.main)
            .sink { [weak self] granted in
                self?.accessibilityGranted = granted
                if granted {
                    self?.startEngine()
                }
            }
    }

    // MARK: - Lifecycle

    /// Start all components if permissions are available.
    func startEngine() {
        guard accessibilityGranted else {
            permissionsManager.requestAccessibility()
            return
        }

        // Wire touch callbacks → processing queue
        touchTracker.onTouchFrame = { [weak self] points in
            self?.processingQueue.async { [weak self] in
                self?.processTouchFrame(points)
            }
        }

        // Wire gesture engine events (supplementary)
        gestureEngine.onEvent = { [weak self] type, event in
            self?.processingQueue.async { [weak self] in
                self?.processGestureEvent(type: type, event: event)
            }
        }

        // Start components
        touchTracker.start()
        gestureEngine.start()
        typingSuppressor.start()

        print("[Edgr] ✅ All engines started")

        if !touchTracker.isAvailable {
            print("[Edgr] ⚠️  MultitouchSupport not available — edge detection disabled")
        }
    }

    /// Stop all components.
    func stopEngine() {
        touchTracker.stop()
        gestureEngine.stop()
        typingSuppressor.stop()
        cursorLock.forceUnlock()

        processingQueue.async { [weak self] in
            self?.slidingState = .idle
        }

        DispatchQueue.main.async { [weak self] in
            self?.isSliding = false
            self?.currentEdge = nil
        }

        print("[Edgr] All engines stopped")
    }

    // MARK: - Touch Processing (runs on processingQueue)

    /// Process a frame of touch data from TouchTracker.
    private func processTouchFrame(_ points: [TouchPoint]) {
        // Read settings (benign race — boolean reads are atomic on ARM/x86-64)
        guard isEnabled else { return }

        // Typing suppression
        guard !typingSuppressor.isActive else {
            if slidingState.isSliding {
                endSlide()
            }
            return
        }

        // Filter to active touches (touching or starting)
        let activePoints = points.filter { $0.state.isActive }

        // Only process single-finger edge touches.
        // Multi-finger gestures (scroll, pinch, etc.) are ignored.
        guard activePoints.count == 1, let point = activePoints.first else {
            if activePoints.isEmpty && slidingState != .idle {
                endSlide()
            }
            return
        }

        let position = point.position

        switch slidingState {
        case .idle:
            // Check if the touch is in an edge zone
            if let edge = edgeDetector.detectEdge(at: position, bottomQuarterMode: bottomQuarterMode) {
                slidingState = .tracking(edge: edge, initialPosition: position)
            }

        case .tracking(let edge, let initialPosition):
            // Verify the touch is still in the same edge zone
            if let detectedEdge = edgeDetector.detectEdge(at: position, bottomQuarterMode: false),
               detectedEdge == edge {
                // Check for sufficient vertical movement to confirm intent
                let dy = position.y - initialPosition.y
                if abs(dy) > 0.02 { // ~2% of trackpad height minimum
                    // Transition to sliding
                    slidingState = .sliding(edge: edge, lastY: position.y, accumulatedDelta: dy)
                    fractionalSteps = 0
                    cursorLock.lockCursor()
                    updateUIState(sliding: true, edge: edge)
                }
            } else {
                // Touch left the edge zone — cancel tracking
                slidingState = .idle
            }

        case .sliding(let edge, let lastY, let accumulated):
            let dy = position.y - lastY
            let newAccumulated = accumulated + dy
            slidingState = .sliding(edge: edge, lastY: position.y, accumulatedDelta: newAccumulated)

            // Rate limiting
            let now = ProcessInfo.processInfo.systemUptime
            guard now - lastStepTime >= minStepInterval else { return }

            // Accumulate fractional steps for smooth control
            let stepSize: CGFloat = 0.03 // ~33 steps for full range
            fractionalSteps += dy / stepSize

            let steps = Int(fractionalSteps)
            if steps != 0 {
                fractionalSteps -= CGFloat(steps)
                lastStepTime = now

                let direction: SlideDirection = steps > 0 ? .up : .down
                let event = EdgeSlideEvent(
                    edge: edge,
                    direction: direction,
                    delta: dy,
                    accumulatedDelta: newAccumulated,
                    steps: abs(steps)
                )
                applyControl(event)
            }

        case .cooldown:
            // Ignore touches during cooldown
            break
        }
    }

    // MARK: - Gesture Engine Events (runs on processingQueue)

    /// Process supplementary CGEventTap events.
    private func processGestureEvent(type: CGEventType, event: CGEvent) {
        // Currently used for monitoring only.
        // Future: could suppress scroll events during active slides
        // by upgrading the tap to .defaultTap and returning nil.
    }

    // MARK: - Hardware Control

    /// Apply a control action to the appropriate hardware controller.
    private func applyControl(_ event: EdgeSlideEvent) {
        let controller: HardwareController = (event.edge == .right)
            ? volumeController
            : brightnessController

        Task.detached(priority: .userInitiated) {
            switch event.direction {
            case .up:
                await controller.increment(by: event.steps)
            case .down:
                await controller.decrement(by: event.steps)
            }
        }
    }

    // MARK: - Slide Lifecycle

    /// End the current slide and enter cooldown.
    private func endSlide() {
        cursorLock.unlockCursor()
        slidingState = .cooldown
        fractionalSteps = 0
        updateUIState(sliding: false, edge: nil)

        // Brief cooldown to prevent immediate re-triggering
        processingQueue.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.slidingState = .idle
        }
    }

    // MARK: - UI Updates

    /// Dispatch UI state changes to the main thread.
    private func updateUIState(sliding: Bool, edge: Edge?) {
        DispatchQueue.main.async { [weak self] in
            self?.isSliding = sliding
            self?.currentEdge = edge
        }
    }

    // MARK: - Cleanup

    deinit {
        stopEngine()
    }
}

// MARK: - SlidingState Equatable (for != .idle check)

extension SlidingState: Equatable {
    static func == (lhs: SlidingState, rhs: SlidingState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle), (.cooldown, .cooldown):
            return true
        case let (.tracking(e1, p1), .tracking(e2, p2)):
            return e1 == e2 && p1 == p2
        case let (.sliding(e1, y1, d1), .sliding(e2, y2, d2)):
            return e1 == e2 && y1 == y2 && d1 == d2
        default:
            return false
        }
    }
}
