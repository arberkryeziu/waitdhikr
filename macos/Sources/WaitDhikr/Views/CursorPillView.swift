import SwiftUI

struct CursorPillView: View {
    @ObservedObject var state: AppState
    @State private var breathe = false
    @State private var appear = false
    @State private var tapPulse = false

    private let gold = Color(red: 0.92, green: 0.80, blue: 0.56)

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(gold.opacity(0.24))
                    .frame(width: 18, height: 18)
                    .scaleEffect(breathe ? 1.3 : 0.78)
                Circle()
                    .fill(gold)
                    .frame(width: 6, height: 6)
            }
            .frame(width: 18, height: 18)

            if state.showAyahInPill {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.ayahOfTheDay.arabic)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                    Text("\(state.ayahOfTheDay.translation) · \(state.ayahOfTheDay.reference)")
                        .font(.system(size: 10.5, weight: .regular))
                        .foregroundColor(gold.opacity(0.92))
                        .lineLimit(1)
                }
                .transition(.opacity)
            } else {
                Text(state.currentPhrase.arabic)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)

                Text(state.currentPhrase.transliteration)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(gold.opacity(0.92))

                if state.currentWaitClickCount > 0 {
                    Text("· \(state.currentWaitClickCount)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.55))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            ZStack {
                VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                Color.black.opacity(0.24)
            }
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(tapPulse ? 0.28 : 0.14), lineWidth: 0.75)
            )
        )
        .scaleEffect(appear ? (tapPulse ? 1.035 : 1.0) : 0.92)
        .opacity(appear ? 1.0 : 0.0)
        .animation(.easeInOut(duration: 0.22), value: state.showAyahInPill)
        .onChange(of: state.currentWaitClickCount) { _, newValue in
            guard newValue > 0 else { return }
            withAnimation(.easeOut(duration: 0.09)) {
                tapPulse = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
                withAnimation(.easeOut(duration: 0.16)) {
                    tapPulse = false
                }
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.22)) {
                appear = true
            }
            withAnimation(.easeInOut(duration: 4.0).repeatForever(autoreverses: true)) {
                breathe = true
            }
        }
    }
}
