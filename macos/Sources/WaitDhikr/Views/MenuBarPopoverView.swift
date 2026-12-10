import SwiftUI
import AppKit

struct MenuBarPopoverView: View {
    @ObservedObject var state: AppState
    let onOpenAccessibility: () -> Void
    @State private var hookStatusMessage: String?
    @State private var copiedCard = false

    private let gold = Color(red: 0.88, green: 0.72, blue: 0.42)
    private let sage = Color(red: 0.56, green: 0.72, blue: 0.62)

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

            if !state.hasCompletedOnboarding {
                onboardingCard
            } else {
                // Live automatic status
                HStack(alignment: .top, spacing: 8) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 7, height: 7)
                        .padding(.top, 4)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(statusHeadline)
                            .font(.system(size: 12, weight: .medium))
                        Text(statusSubline)
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                if (state.mouseClickDhikrEnabled || state.desktopAppWatcherEnabled) && !state.accessibilityGranted {
                    Button(action: onOpenAccessibility) {
                        Text("Grant Accessibility to enable auto-detection →")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.orange)
                    }
                    .buttonStyle(.plain)
                }

                // Clearly labeled optional manual actions
                HStack(spacing: 8) {
                    Button(action: {
                        if state.isWaiting {
                            state.stopWaiting()
                        } else {
                            state.startWaiting(label: "Preview")
                        }
                    }) {
                        Text(state.isWaiting ? "Hide Pill" : "Preview Pill")
                            .font(.system(size: 11.5, weight: .medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(state.isWaiting ? gold.opacity(0.24) : Color.primary.opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button(action: {
                        state.startEyeBreathReset(duration: 20, showAyah: true)
                    }) {
                        Text("Take 20s Reset")
                            .font(.system(size: 11.5, weight: .medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(Color.primary.opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                Divider()

                // Pure essential toggles — Dhikr adapts contextually by time & wait duration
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

                    Toggle("Launch at login", isOn: Binding(
                        get: { state.launchAtLoginEnabled },
                        set: { state.setLaunchAtLogin($0) }
                    ))
                    .font(.system(size: 12))
                    .toggleStyle(.switch)
                }

                if let salah = state.preSalahHint {
                    Text(salah.shortText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(gold)
                }

                // Calm daily reflection + 1-click Barakah Card copy
                Button(action: {
                    if BarakahCardRenderer.copyCardToClipboard(
                        waits: state.waitsReclaimedToday,
                        remembrances: state.remembrancesToday,
                        reclaimedSeconds: state.reclaimedSecondsToday
                    ) {
                        copiedCard = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { copiedCard = false }
                    }
                }) {
                    HStack(spacing: 4) {
                        Text(copiedCard
                             ? "Barakah card copied to clipboard"
                             : "Today: \(state.waitsReclaimedToday) \(state.waitsReclaimedToday == 1 ? "wait" : "waits") reclaimed · Copy card")
                            .font(.system(size: 10.5))
                            .foregroundColor(copiedCard ? sage : .secondary)
                    }
                }
                .buttonStyle(.plain)

                Divider()

                HStack {
                    Button(action: {
                        hookStatusMessage = state.installClaudeCodeHook()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                            hookStatusMessage = nil
                        }
                    }) {
                        Text(hookStatusMessage ?? "Install Claude Code hook")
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
        }
        .padding(14)
        .frame(width: 278)
        .onAppear {
            state.refreshAccessibilityStatus()
            state.refreshLaunchAtLoginStatus()
            state.refreshPreSalahHint()
        }
    }

    private var onboardingCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("Runs quietly in the background.")
                .font(.system(size: 13, weight: .semibold))

            VStack(alignment: .leading, spacing: 8) {
                Text("1. **Automatic:** Whenever Replit, Claude, ChatGPT, or Cursor is thinking, a frosted Dhikr pill glides beside your cursor — nothing to click.")
                Text("2. **Contextual:** Remembrance deepens from Tasbih to Dua to a daily Ayah based on time of day and wait length.")
                Text("3. **One permission:** Allow Accessibility once so WaitDhikr can watch AI waits cleanly.")
            }
            .font(.system(size: 11.5))
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            if !state.accessibilityGranted {
                Button(action: onOpenAccessibility) {
                    Text("Open Accessibility Settings")
                        .font(.system(size: 12, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(gold.opacity(0.22))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            Button(action: {
                state.hasCompletedOnboarding = true
            }) {
                Text("Start quietly")
                    .font(.system(size: 12, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Color.primary.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private var statusColor: Color {
        if !state.accessibilityGranted && state.desktopAppWatcherEnabled {
            return .orange
        }
        return state.isWaiting ? gold : sage
    }

    private var statusHeadline: String {
        if state.isWaiting {
            return "Active · \(state.waitLabel)"
        }
        if !state.desktopAppWatcherEnabled {
            return "Auto-detection paused"
        }
        if !state.accessibilityGranted {
            return "Waiting for Accessibility"
        }
        return "Watching Replit, Claude & ChatGPT"
    }

    private var statusSubline: String {
        if state.isWaiting {
            return "Fades away automatically when finished."
        }
        if !state.accessibilityGranted && state.desktopAppWatcherEnabled {
            return "Enable WaitDhikr in System Settings once."
        }
        return "Appears automatically while AI thinks · Option+D anytime"
    }

    private func formatReclaimed(_ seconds: Int) -> String {
        if seconds < 60 { return "\(seconds)s" }
        return "\(seconds / 60)m"
    }
}
