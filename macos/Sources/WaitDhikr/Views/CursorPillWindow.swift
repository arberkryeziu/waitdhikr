import Cocoa
import SwiftUI
import Combine

/// High-performance, zero-lag cursor-following frosted pill.
/// Event-driven mouse tracking (0% CPU when mouse is still) + cached panel sizing.
final class CursorPillController {
    private var panel: NSPanel?
    private var globalMoveMonitor: Any?
    private var localMoveMonitor: Any?
    private var stateCancellable: AnyCancellable?
    private var cachedSize: NSSize = NSSize(width: 240, height: 40)

    func show() {
        if panel == nil {
            let hosting = NSHostingView(rootView: CursorPillView(state: AppState.shared))
            hosting.translatesAutoresizingMaskIntoConstraints = false

            let panel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 240, height: 40),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.level = .statusBar
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.ignoresMouseEvents = true
            panel.isReleasedWhenClosed = false
            panel.contentView = hosting
            self.panel = panel

            // Recompute fittingSize only when phrase/count changes — never on mousemove
            stateCancellable = AppState.shared.objectWillChange
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in
                    DispatchQueue.main.async {
                        self?.refreshSize()
                    }
                }
        }

        refreshSize()
        snapToCursor()
        panel?.alphaValue = 0.0
        panel?.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.20
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel?.animator().alphaValue = 1.0
        }
        startTracking()
    }

    func hide() {
        stopTracking()
        guard let panel = panel else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0.0
        }, completionHandler: {
            if !AppState.shared.isWaiting {
                panel.orderOut(nil)
            }
        })
    }

    private func startTracking() {
        stopTracking()
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged]

        globalMoveMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            self?.snapToCursor()
        }
        localMoveMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.snapToCursor()
            return event
        }
    }

    private func stopTracking() {
        if let m = globalMoveMonitor {
            NSEvent.removeMonitor(m)
            globalMoveMonitor = nil
        }
        if let m = localMoveMonitor {
            NSEvent.removeMonitor(m)
            localMoveMonitor = nil
        }
    }

    private func refreshSize() {
        guard let panel = panel, let content = panel.contentView else { return }
        let size = content.fittingSize
        guard size.width > 10 && size.height > 10 else { return }
        cachedSize = size
        panel.setContentSize(size)
        snapToCursor()
    }

    private func snapToCursor() {
        guard let panel = panel else { return }
        let mouse = NSEvent.mouseLocation
        let w = cachedSize.width
        let h = cachedSize.height

        var x = mouse.x + 18
        var y = mouse.y - h - 14

        if let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main {
            let visible = screen.visibleFrame
            if x + w > visible.maxX - 10 {
                x = mouse.x - w - 16
            }
            if y < visible.minY + 10 {
                y = mouse.y + 18
            }
        }
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}
