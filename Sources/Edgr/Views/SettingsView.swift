import SwiftUI

// =============================================================================
// SettingsView — MenuBarExtra popover content
// =============================================================================

struct SettingsView: View {
    @ObservedObject var coordinator: SlidingCoordinator

    var body: some View {
        VStack(spacing: 12) {
            // Header
            headerSection

            Divider()

            if !coordinator.accessibilityGranted {
                PermissionsView(coordinator: coordinator)
            } else {
                // Controls
                controlsSection

                Divider()

                // Status
                statusSection

                Divider()

                // Info
                infoSection
            }

            Divider()

            // Footer
            footerSection
        }
        .padding(16)
        .frame(width: 280)
    }

    // MARK: - Sections

    private var headerSection: some View {
        HStack(spacing: 8) {
            Image(systemName: "hand.point.up.braille")
                .font(.title2)
                .foregroundStyle(.linearGradient(
                    colors: [.blue, .purple],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))

            VStack(alignment: .leading, spacing: 1) {
                Text("Edgr")
                    .font(.headline)
                Text("Trackpad Edge Controls")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            // Status indicator
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
                .overlay(
                    Circle()
                        .fill(statusColor.opacity(0.3))
                        .frame(width: 14, height: 14)
                )
        }
    }

    private var controlsSection: some View {
        VStack(spacing: 8) {
            Toggle("Enable Edgr", isOn: $coordinator.isEnabled)
                .toggleStyle(.switch)

            Toggle("Bottom Quarter Mode", isOn: $coordinator.bottomQuarterMode)
                .toggleStyle(.switch)
                .disabled(!coordinator.isEnabled)

            if coordinator.bottomQuarterMode {
                Text("Only responds to touches in the bottom 25% of the trackpad")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 4)
            }
        }
    }

    private var statusSection: some View {
        Group {
            if coordinator.isSliding, let edge = coordinator.currentEdge {
                HStack(spacing: 6) {
                    Image(systemName: edge == .left ? "sun.max.fill" : "speaker.wave.2.fill")
                        .foregroundColor(.accentColor)

                    Text("Adjusting \(edge == .left ? "Brightness" : "Volume")")
                        .font(.caption)
                        .foregroundColor(.accentColor)

                    Spacer()
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 8)
                .background(Color.accentColor.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                HStack(spacing: 6) {
                    Image(systemName: coordinator.isEnabled ? "checkmark.circle.fill" : "pause.circle.fill")
                        .foregroundColor(coordinator.isEnabled ? .green : .secondary)

                    Text(coordinator.isEnabled ? "Ready — slide trackpad edges" : "Paused")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Spacer()
                }
            }
        }
    }

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text("Left Edge → Brightness")
                    .font(.caption)
            } icon: {
                Image(systemName: "sun.max")
                    .font(.caption)
                    .frame(width: 16)
            }

            Label {
                Text("Right Edge → Volume")
                    .font(.caption)
            } icon: {
                Image(systemName: "speaker.wave.2")
                    .font(.caption)
                    .frame(width: 16)
            }
        }
        .foregroundColor(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var footerSection: some View {
        HStack {
            Button("About") {
                // Future: show about window
            }
            .buttonStyle(.link)

            Spacer()

            Button("Quit Edgr") {
                NSApplication.shared.terminate(nil)
            }
        }
        .font(.caption)
    }

    // MARK: - Helpers

    private var statusColor: Color {
        if !coordinator.accessibilityGranted {
            return .orange
        }
        if coordinator.isSliding {
            return .blue
        }
        return coordinator.isEnabled ? .green : .gray
    }
}
