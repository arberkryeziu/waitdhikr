import SwiftUI

struct CursorPillView: View {
    @ObservedObject var state: AppState
    @State private var tapPulse = false

    private let gold = Color(red: 0.92, green: 0.80, blue: 0.56)
    private let horizonAmber = Color(red: 0.95, green: 0.68, blue: 0.44)

    var body: some View {
        let dotColor = state.preSalahHint != nil ? horizonAmber : gold
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(dotColor.opacity(0.24))
                    .frame(width: 14, height: 14)
                Circle()
                    .fill(dotColor)
                    .frame(width: 6, height: 6)
            }
            .frame(width: 14, height: 14)

            if let salah = state.preSalahHint {
                Text(salah.shortText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
            } else if state.showAyahInPill {
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.ayahOfTheDay.arabic)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                    Text("\(state.ayahOfTheDay.translation) · \(state.ayahOfTheDay.reference)")
                        .font(.system(size: 10.5, weight: .regular))
                        .foregroundColor(gold.opacity(0.92))
                        .lineLimit(1)
                }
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
        .scaleEffect(tapPulse ? 1.035 : 1.0)
        .onChange(of: state.currentWaitClickCount) { _, newValue in
            guard newValue > 0 else { return }
            withAnimation(.easeOut(duration: 0.08)) {
                tapPulse = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.10) {
                withAnimation(.easeOut(duration: 0.14)) {
                    tapPulse = false
                }
            }
        }
    }
}
