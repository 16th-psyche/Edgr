import SwiftUI

// =============================================================================
// PermissionsView — Accessibility permission guidance
// =============================================================================

struct PermissionsView: View {
    @ObservedObject var coordinator: SlidingCoordinator

    var body: some View {
        VStack(spacing: 12) {
            // Warning icon
            Image(systemName: "lock.shield")
                .font(.system(size: 32))
                .foregroundStyle(.linearGradient(
                    colors: [.orange, .red],
                    startPoint: .top,
                    endPoint: .bottom
                ))

            Text("Accessibility Permission Required")
                .font(.subheadline)
                .fontWeight(.semibold)
                .multilineTextAlignment(.center)

            Text("Edgr needs Accessibility access to detect trackpad gestures and adjust system controls.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            Divider()

            // Steps
            VStack(alignment: .leading, spacing: 8) {
                stepRow(number: 1, text: "Open System Settings")
                stepRow(number: 2, text: "Go to Privacy & Security → Accessibility")
                stepRow(number: 3, text: "Toggle on Edgr")
            }

            Divider()

            // Action buttons
            VStack(spacing: 6) {
                Button(action: {
                    coordinator.permissionsManager.requestAccessibility()
                }) {
                    HStack {
                        Image(systemName: "gearshape")
                        Text("Grant Permission")
                    }
                    .frame(maxWidth: .infinity)
                }
                .controlSize(.large)
                .buttonStyle(.borderedProminent)

                Button("Open System Settings") {
                    coordinator.permissionsManager.openAccessibilitySettings()
                }
                .buttonStyle(.link)
                .font(.caption)
            }

            // Polling indicator
            HStack(spacing: 4) {
                ProgressView()
                    .controlSize(.mini)
                Text("Waiting for permission…")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 4)
        }
    }

    // MARK: - Helpers

    private func stepRow(number: Int, text: String) -> some View {
        HStack(spacing: 8) {
            Text("\(number)")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 18, height: 18)
                .background(Circle().fill(Color.accentColor))

            Text(text)
                .font(.caption)
                .foregroundColor(.primary)
        }
    }
}
