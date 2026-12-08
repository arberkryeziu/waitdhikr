import Cocoa
import SwiftUI

struct EyeBreathOverlayView: View {
    @ObservedObject var state: AppState
    @State private var breatheIn = true

    private let gold = Color(red: 0.92, green: 0.80, blue: 0.56)

    var body: some View {
        ZStack {
            // Native full-screen frosted glass blur
            VisualEffectBlur(material: .fullScreenUI, blendingMode: .behindWindow)
                .ignoresSafeArea()
            Color.black.opacity(0.42)
                .ignoresSafeArea()

            VStack(spacing: 40) {
                Spacer()

                ZStack {
                    Circle()
                        .stroke(gold.opacity(0.22), lineWidth: 1)
                        .frame(width: 240, height: 240)
                        .scaleEffect(breatheIn ? 1.14 : 0.86)
                    Circle()
                        .fill(gold.opacity(0.08))
                        .frame(width: 240, height: 240)
                        .scaleEffect(breatheIn ? 1.10 : 0.82)

                    VStack(spacing: 12) {
                        if state.eyeResetShowsAyah {
                            Text(state.ayahOfTheDay.arabic)
                                .font(.system(size: 30, weight: .semibold))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                            Text(state.ayahOfTheDay.translation)
                                .font(.system(size: 14, weight: .regular))
                                .foregroundColor(gold)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: 420)
                            Text(state.ayahOfTheDay.reference)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.white.opacity(0.45))
                        } else {
                            Text(state.currentPhrase.arabic)
                                .font(.system(size: 36, weight: .semibold))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                            Text(state.currentPhrase.transliteration)
                                .font(.system(size: 15, weight: .regular))
                                .foregroundColor(gold)
                        }
                    }
                    .padding(.horizontal, 24)
                }

                VStack(spacing: 8) {
                    Text("Look 6 meters away · Breathe")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(.white.opacity(0.85))
                    Text("\(state.eyeResetSecondsLeft)s")
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundColor(.white.opacity(0.45))
                }

                Spacer()

                Button(action: {
                    state.finishEyeBreathReset(completed: false)
                }) {
                    Text("Esc")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.45))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .overlay(
                            Capsule().stroke(Color.white.opacity(0.2), lineWidth: 0.75)
                        )
                }
                .buttonStyle(.plain)
                .padding(.bottom, 36)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 4.0).repeatForever(autoreverses: true)) {
                breatheIn.toggle()
            }
        }
    }
}

final class EyeBreathOverlayController {
    private var windows: [NSWindow] = []
    private var localKeyMonitor: Any?
    private var globalKeyMonitor: Any?

    func show() {
        hide()
        for screen in NSScreen.screens {
            let hosting = NSHostingView(rootView: EyeBreathOverlayView(state: AppState.shared))
            let window = NSWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.level = .screenSaver
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.isOpaque = false
            window.backgroundColor = .clear
            window.contentView = hosting
            window.orderFrontRegardless()
            windows.append(window)
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                AppState.shared.finishEyeBreathReset(completed: false)
                return nil
            }
            return event
        }
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                AppState.shared.finishEyeBreathReset(completed: false)
            }
        }
    }

    func hide() {
        if let m = localKeyMonitor {
            NSEvent.removeMonitor(m)
            localKeyMonitor = nil
        }
        if let m = globalKeyMonitor {
            NSEvent.removeMonitor(m)
            globalKeyMonitor = nil
        }
        for window in windows {
            window.orderOut(nil)
        }
        windows.removeAll()
    }
}
