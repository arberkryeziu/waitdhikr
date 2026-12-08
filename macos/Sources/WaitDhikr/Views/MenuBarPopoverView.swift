import SwiftUI
import AppKit

struct MenuBarPopoverView: View {
    @ObservedObject var state: AppState
    let onOpenAccessibility: () -> Void
    @State private var copiedHook = false

    private let gold = Color(red: 0.88, green: 0.72, blue: 0.42)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Minimal header
            HStack(alignment: .firstTextBaseline) {
                Text("WaitDhikr")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Text("\(state.remembrancesToday) · \(formatReclaimed(state.reclaimedSecondsToday))")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
            }

            // Two quiet actions
            HStack(spacing: 8) {
                Button(action: {
                    if state.isWaiting {
                        state.stopWaiting()
                    } else {
                        state.startWaiting(label: "Replit")
                    }
                }) {
                    Text(state.isWaiting ? "Stop Pill" : "Wait Pill")
                        .font(.system(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(state.isWaiting ? gold.opacity(0.24) : Color.primary.opacity(0.07))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(action: {
                    state.startEyeBreathReset(duration: 20, showAyah: true)
                }) {
                    Text("Ayah & Reset")
                        .font(.system(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color.primary.opacity(0.07))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Divider()

            // Pure essential toggles — Dhikr adapts contextually by time of day
            VStack(alignment: .leading, spacing: 9) {
                Toggle("Auto-detect Replit & Claude", isOn: $state.desktopAppWatcherEnabled)
                    .font(.system(size: 12))
                    .toggleStyle(.switch)

                Toggle("Mouseclick whisper", isOn: $state.mouseClickDhikrEnabled)
                    .font(.system(size: 12))
                    .toggleStyle(.switch)

                Toggle("Subtle completion chime", isOn: $state.subtleChimeEnabled)
                    .font(.system(size: 12))
                    .toggleStyle(.switch)

                if (state.mouseClickDhikrEnabled || state.desktopAppWatcherEnabled) && !state.accessibilityGranted {
                    Button(action: onOpenAccessibility) {
                        Text("Accessibility needed (toggle off/on after rebuilds)")
                            .font(.system(size: 10.5))
                            .foregroundColor(.orange)
                    }
                    .buttonStyle(.plain)
                }
            }

            Divider()

            HStack {
                Button(action: copyClaudeHook) {
                    Text(copiedHook ? "Copied hook" : "Copy Claude / CLI hook")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(width: 264)
        .onAppear {
            state.refreshAccessibilityStatus()
        }
    }

    private func formatReclaimed(_ seconds: Int) -> String {
        if seconds < 60 { return "\(seconds)s" }
        return "\(seconds / 60)m"
    }

    private func copyClaudeHook() {
        let hookJson = """
        {
          "hooks": {
            "UserPromptSubmit": [{ "hooks": [{ "type": "command", "command": "curl -s 'http://127.0.0.1:47831/start?label=Claude' >/dev/null || true" }] }],
            "Stop": [{ "hooks": [{ "type": "command", "command": "curl -s 'http://127.0.0.1:47831/stop' >/dev/null || true" }] }]
          }
        }
        """
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(hookJson, forType: .string)
        copiedHook = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copiedHook = false }
    }
}
