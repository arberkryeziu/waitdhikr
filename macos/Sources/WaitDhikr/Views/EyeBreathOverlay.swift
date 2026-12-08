import SwiftUI
import AppKit

struct EyeBreathOverlayView: View {
    @ObservedObject var state: AppState
    let onDismiss: () -> Void
    @State private var breatheIn = false

    private let gold = Color(red: 0.92, green: 0.80, blue: 0.56)

    var body: some View {
        ZStack {
            // Native frosted macOS blur over the user's screen
            VisualEffectBlur(material: .fullScreenUI, blendingMode: .behindWindow)
                .ignoresSafeArea()
            Color.black.opacity(0.44)
                .ignoresSafeArea()

            VStack(spacing: 36) {
                Spacer()

                // Delicate standalone breathing halo — never collides with the Ayah text
                ZStack {
                    Circle()
                        .stroke(gold.opacity(0.24), lineWidth: 1)
                        .frame(width: 112, height: 112)
                        .scaleEffect(breatheIn ? 1.18 : 0.86)

                    Circle()
                        .fill(gold.opacity(0.11))
                        .frame(width: 84, height: 84)
                        .scaleEffect(breatheIn ? 1.14 : 0.82)

                    Circle()
                        .fill(gold.opacity(0.92))
                        .frame(width: 8, height: 8)
                }
                .animation(.easeInOut(duration: 4.0).repeatForever(autoreverses: true), value: breatheIn)

                // Open editorial typography column — generous breathing room for any Ayah length
                VStack(spacing: 14) {
                    if state.eyeResetShowsAyah {
                        Text(state.ayahOfTheDay.arabic)
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .lineSpacing(8)

                        Text(state.ayahOfTheDay.translation)
                            .font(.system(size: 16, weight: .regular))
                            .foregroundColor(gold)
                            .multilineTextAlignment(.center)
                            .lineSpacing(4)
                            .frame(maxWidth: 540)

                        Text(state.ayahOfTheDay.reference)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.45))
                    } else {
                        Text(state.currentPhrase.arabic)
                            .font(.system(size: 40, weight: .semibold))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)

                        Text(state.currentPhrase.transliteration)
                            .font(.system(size: 16, weight: .regular))
                            .foregroundColor(gold)
                    }
                }
                .padding(.horizontal, 40)

                VStack(spacing: 6) {
                    Text("Look 6 meters away · Breathe")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundColor(.white.opacity(0.8))

                    Text("\(state.eyeResetSecondsLeft)s")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.45))
                }

                Spacer()

                Button(action: onDismiss) {
                    Text("Esc")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.5))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .overlay(Capsule().stroke(Color.white.opacity(0.16), lineWidth: 0.75))
                }
                .buttonStyle(.plain)
                .padding(.bottom, 34)
            }
        }
        .onAppear {
            breatheIn = true
        }
    }
}

final class EyeBreathOverlayController {
    private var windows: [NSWindow] = []
    private var escMonitor: Any?

    func show() {
        hide()

        for screen in NSScreen.screens {
            let win = NSWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            win.isOpaque = false
            win.backgroundColor = .clear
            win.level = .screenSaver
            win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            win.contentView = NSHostingView(rootView: EyeBreathOverlayView(state: AppState.shared) {
                AppState.shared.finishEyeBreathReset(completed: false)
            })
            win.alphaValue = 0.0
            win.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.45
                win.animator().alphaValue = 1.0
            }
            windows.append(win)
        }

        escMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                AppState.shared.finishEyeBreathReset(completed: false)
                return nil
            }
            return event
        }
    }

    func hide() {
        if let monitor = escMonitor {
            NSEvent.removeMonitor(monitor)
            escMonitor = nil
        }
        let toClose = windows
        windows.removeAll()
        for win in toClose {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.25
                win.animator().alphaValue = 0.0
            }, completionHandler: {
                win.orderOut(nil)
            })
        }
    }
}
