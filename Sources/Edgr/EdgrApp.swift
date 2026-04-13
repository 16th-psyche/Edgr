import SwiftUI

// =============================================================================
// EdgrApp — Application Entry Point
// =============================================================================
//
// Menu-bar-only macOS app using MenuBarExtra (macOS 13+).
// The app runs as a background agent (LSUIElement = YES in Info.plist)
// with no Dock icon or main window.
//

@main
struct EdgrApp: App {
    @StateObject private var coordinator = SlidingCoordinator()

    var body: some Scene {
        MenuBarExtra {
            SettingsView(coordinator: coordinator)
        } label: {
            Label("Edgr", systemImage: statusIcon)
        }
        .menuBarExtraStyle(.window)
    }

    /// Dynamic menu bar icon based on current state.
    private var statusIcon: String {
        if !coordinator.accessibilityGranted {
            return "hand.raised.slash"
        }
        if coordinator.isSliding {
            return "hand.point.up.braille.fill"
        }
        return coordinator.isEnabled
            ? "hand.point.up.braille"
            : "hand.point.up.braille"
    }
}
