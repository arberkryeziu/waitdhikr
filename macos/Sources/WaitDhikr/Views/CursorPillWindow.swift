import Cocoa
import SwiftUI
import Combine
import CoreVideo

/// 120Hz ProMotion micro-spring frosted cursor pill.
/// - Caches screen visibleFrames (zero WindowServer queries on mousemove).
/// - Selective layout updates (never recalculates fittingSize on 1s timer ticks).
/// - Frame-synced CVDisplayLink critically-damped glide that auto-stops at rest (0.0% CPU).
final class CursorPillController {
    private var panel: NSPanel?
    private var globalMoveMonitor: Any?
    private var localMoveMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    private var cancellables: Set<AnyCancellable> = []

    private var cachedSize: NSSize = NSSize(width: 240, height: 40)
    private var cachedScreenFrames: [(frame: NSRect, visible: NSRect)] = []

    private var displayLink: CVDisplayLink?
    private var currentOrigin: NSPoint = .zero
    private var targetOrigin: NSPoint = .zero
    private var hasInitialPosition = false

    init() {
        refreshScreenCache()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshScreenCache()
        }
    }

    deinit {
        stopDisplayLink()
        if let obs = screenObserver {
            NotificationCenter.default.removeObserver(obs)
        }
    }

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

            // Recompute fittingSize ONLY when displayed content changes
            let state = AppState.shared
            Publishers.Merge4(
                state.$currentWaitDhikrIndex.map { _ in () },
                state.$currentWaitClickCount.map { _ in () },
                state.$showAyahInPill.map { _ in () },
                state.$waitDepthStage.map { _ in () }
            )
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.refreshSize()
                }
            }
            .store(in: &cancellables)
        }

        refreshScreenCache()
        refreshSize()
        hasInitialPosition = false
        updateTargetFromCursor(snapImmediately: true)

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
        stopDisplayLink()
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

    private func refreshScreenCache() {
        cachedScreenFrames = NSScreen.screens.map { ($0.frame, $0.visibleFrame) }
    }

    private func startTracking() {
        stopTracking()
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged]

        globalMoveMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            self?.updateTargetFromCursor(snapImmediately: false)
        }
        localMoveMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.updateTargetFromCursor(snapImmediately: false)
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
        if abs(size.width - cachedSize.width) > 1 || abs(size.height - cachedSize.height) > 1 {
            cachedSize = size
            panel.setContentSize(size)
            updateTargetFromCursor(snapImmediately: !hasInitialPosition)
        }
    }

    private func updateTargetFromCursor(snapImmediately: Bool) {
        let mouse = NSEvent.mouseLocation
        let w = cachedSize.width
        let h = cachedSize.height

        var x = mouse.x + 18
        var y = mouse.y - h - 14

        if let screen = cachedScreenFrames.first(where: { $0.frame.contains(mouse) }) ?? cachedScreenFrames.first {
            let visible = screen.visible
            if x + w > visible.maxX - 10 {
                x = mouse.x - w - 16
            }
            if y < visible.minY + 10 {
                y = mouse.y + 18
            }
        }

        targetOrigin = NSPoint(x: x, y: y)

        if snapImmediately || !hasInitialPosition {
            hasInitialPosition = true
            currentOrigin = targetOrigin
            panel?.setFrameOrigin(currentOrigin)
        } else {
            startDisplayLinkIfNeeded()
        }
    }

    private func startDisplayLinkIfNeeded() {
        if let link = displayLink {
            if !CVDisplayLinkIsRunning(link) {
                CVDisplayLinkStart(link)
            }
            return
        }

        var linkRef: CVDisplayLink?
        guard CVDisplayLinkCreateWithActiveCGDisplays(&linkRef) == kCVReturnSuccess,
              let link = linkRef else {
            panel?.setFrameOrigin(targetOrigin)
            return
        }

        let callback: CVDisplayLinkOutputCallback = { _, _, _, _, _, userInfo in
            guard let userInfo = userInfo else { return kCVReturnSuccess }
            let controller = Unmanaged<CursorPillController>.fromOpaque(userInfo).takeUnretainedValue()
            DispatchQueue.main.async {
                controller.stepMicroSpring()
            }
            return kCVReturnSuccess
        }

        CVDisplayLinkSetOutputCallback(link, callback, Unmanaged.passUnretained(self).toOpaque())
        displayLink = link
        CVDisplayLinkStart(link)
    }

    private func stopDisplayLink() {
        if let link = displayLink {
            if CVDisplayLinkIsRunning(link) {
                CVDisplayLinkStop(link)
            }
            displayLink = nil
        }
    }

    private func stepMicroSpring() {
        guard let panel = panel else {
            stopDisplayLink()
            return
        }

        let dx = targetOrigin.x - currentOrigin.x
        let dy = targetOrigin.y - currentOrigin.y

        // Auto-pause CVDisplayLink once settled (< 0.35pt) for 0.0% idle CPU
        if abs(dx) < 0.35 && abs(dy) < 0.35 {
            currentOrigin = targetOrigin
            panel.setFrameOrigin(currentOrigin)
            if let link = displayLink, CVDisplayLinkIsRunning(link) {
                CVDisplayLinkStop(link)
            }
            return
        }

        // Crisp liquid-glass micro-spring interpolation
        let factor: CGFloat = 0.34
        currentOrigin.x += dx * factor
        currentOrigin.y += dy * factor
        panel.setFrameOrigin(currentOrigin)
    }
}
