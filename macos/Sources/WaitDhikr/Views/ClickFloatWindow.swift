import Cocoa
import SwiftUI

struct ClickFloatView: View {
    let phrase: DhikrPhrase
    @State private var floatUp = false

    private let gold = Color(red: 0.92, green: 0.80, blue: 0.56)

    var body: some View {
        HStack(spacing: 6) {
            Text(phrase.arabic)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
            Text(phrase.transliteration)
                .font(.system(size: 11, weight: .regular))
                .foregroundColor(gold.opacity(0.92))
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(
            ZStack {
                VisualEffectBlur(material: .hudWindow, blendingMode: .behindWindow)
                Color.black.opacity(0.18)
            }
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 0.6))
        )
        .offset(y: floatUp ? -20 : 0)
        .opacity(floatUp ? 0.0 : 0.96)
        .onAppear {
            withAnimation(.easeOut(duration: 1.25)) {
                floatUp = true
            }
        }
    }
}

final class ClickFloatController {
    private var activePanels: [NSPanel] = []

    func showNearCursor(phrase: DhikrPhrase) {
        let mouse = NSEvent.mouseLocation
        let hosting = NSHostingView(rootView: ClickFloatView(phrase: phrase))
        let size = hosting.fittingSize

        let panel = NSPanel(
            contentRect: NSRect(
                x: mouse.x + 14,
                y: mouse.y + 12,
                width: max(size.width, 150),
                height: max(size.height + 24, 52)
            ),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.contentView = hosting
        panel.orderFrontRegardless()

        activePanels.append(panel)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.35) { [weak self, weak panel] in
            panel?.orderOut(nil)
            if let panel = panel {
                self?.activePanels.removeAll { $0 === panel }
            }
        }
    }
}
