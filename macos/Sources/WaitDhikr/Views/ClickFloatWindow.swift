import Cocoa
import SwiftUI

final class ClickFloatSlotState: ObservableObject {
    @Published var phrase: DhikrPhrase = ContextualDhikr.shortPhrases().first!
    @Published var token: UUID = UUID()
}

struct ClickFloatView: View {
    @ObservedObject var slot: ClickFloatSlotState
    @State private var floatUp = false

    private let gold = Color(red: 0.92, green: 0.80, blue: 0.56)

    var body: some View {
        HStack(spacing: 6) {
            Text(slot.phrase.arabic)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
            Text(slot.phrase.transliteration)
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
        .id(slot.token)
        .onAppear {
            floatUp = false
            withAnimation(.easeOut(duration: 1.25)) {
                floatUp = true
            }
        }
    }
}

/// Zero-allocation reusable 2-panel pool for Mouseclick Whispers.
final class ClickFloatController {
    private struct PooledSlot {
        let panel: NSPanel
        let state: ClickFloatSlotState
        var hideWorkItem: DispatchWorkItem?
    }

    private var pool: [PooledSlot] = []
    private var nextIndex = 0

    private func ensurePool() {
        guard pool.isEmpty else { return }
        for _ in 0..<2 {
            let state = ClickFloatSlotState()
            let hosting = NSHostingView(rootView: ClickFloatView(slot: state))
            let panel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 220, height: 52),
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
            panel.isReleasedWhenClosed = false
            panel.contentView = hosting
            pool.append(PooledSlot(panel: panel, state: state, hideWorkItem: nil))
        }
    }

    func showNearCursor(phrase: DhikrPhrase) {
        ensurePool()
        let idx = nextIndex % pool.count
        nextIndex += 1

        pool[idx].hideWorkItem?.cancel()

        let slot = pool[idx]
        slot.state.phrase = phrase
        slot.state.token = UUID()

        let mouse = NSEvent.mouseLocation
        let size = slot.panel.contentView?.fittingSize ?? NSSize(width: 180, height: 34)
        slot.panel.setFrame(
            NSRect(
                x: mouse.x + 14,
                y: mouse.y + 12,
                width: max(size.width, 150),
                height: max(size.height + 24, 52)
            ),
            display: true
        )
        slot.panel.orderFrontRegardless()

        let work = DispatchWorkItem { [weak panel = slot.panel] in
            panel?.orderOut(nil)
        }
        pool[idx].hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.32, execute: work)
    }
}
