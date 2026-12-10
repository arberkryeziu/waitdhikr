import Cocoa
import SwiftUI
import Combine
import QuartzCore

/// Lightweight lock-free latency recorder for real performance measurement (`GET /perf`).
final class PerfMetrics {
    static let shared = PerfMetrics()
    private var samplesUs: [Double] = []
    private let maxSamples = 500
    private var totalMoves: Int = 0
    private var lastAXScanMs: Double = 0

    func recordMove(microseconds: Double) {
        totalMoves += 1
        if samplesUs.count < maxSamples {
            samplesUs.append(microseconds)
        } else {
            samplesUs[totalMoves % maxSamples] = microseconds
        }
    }

    func recordAXScan(milliseconds: Double) {
        lastAXScanMs = milliseconds
    }

    func report() -> String {
        guard !samplesUs.isEmpty else {
            return "moves=0 | move the mouse while the pill is visible to measure latency | last_ax_scan_ms=\(String(format: "%.2f", lastAXScanMs))"
        }
        let sorted = samplesUs.sorted()
        let p50 = sorted[sorted.count / 2]
        let p95 = sorted[min(Int(Double(sorted.count) * 0.95), sorted.count - 1)]
        let p99 = sorted[min(Int(Double(sorted.count) * 0.99), sorted.count - 1)]
        let avg = sorted.reduce(0, +) / Double(sorted.count)
        return String(
            format: "moves=%d | avg=%.1f us | p50=%.1f us | p95=%.1f us | p99=%.1f us (%.3f ms) | last_ax_scan_ms=%.2f",
            totalMoves, avg, p50, p95, p99, p99 / 1000.0, lastAXScanMs
        )
    }
}

/// True zero-lag GPU-composited cursor pill:
/// Instead of calling NSWindow.setFrameOrigin() on mousemove (which triggers slow WindowServer IPC
/// + shadow recalculation + behind-window blur invalidation), we keep ONE stationary transparent
/// full-screen click-through NSPanel and move a single layer-backed subview inside it with
/// CATransaction.setDisableActions(true) — sub-100 microsecond latency, 0 trail lag.
final class CursorPillController {
    private var overlayPanel: NSPanel?
    private var pillContainer: NSView?
    private var blurView: NSVisualEffectView?
    private var hostingView: NSHostingView<CursorPillView>?

    private var globalMoveMonitor: Any?
    private var localMoveMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    private var cancellables: Set<AnyCancellable> = []

    private var cachedSize: NSSize = NSSize(width: 240, height: 38)
    private var activeScreenFrame: NSRect = .zero
    private var activeVisibleFrame: NSRect = .zero
    private var cachedScreens: [(frame: NSRect, visible: NSRect)] = []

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
        stopTracking()
        if let obs = screenObserver {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    func show() {
        refreshScreenCache()
        let mouse = NSEvent.mouseLocation
        let targetScreen = cachedScreens.first(where: { $0.frame.contains(mouse) }) ?? cachedScreens.first
        let screenFrame = targetScreen?.frame ?? NSScreen.main?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let visibleFrame = targetScreen?.visible ?? screenFrame

        if overlayPanel == nil {
            buildOverlay(frame: screenFrame)
        }

        if activeScreenFrame != screenFrame {
            activeScreenFrame = screenFrame
            activeVisibleFrame = visibleFrame
            overlayPanel?.setFrame(screenFrame, display: false)
        } else {
            activeVisibleFrame = visibleFrame
        }

        refreshPillSize()
        movePillInstantly(toGlobalMouse: mouse)

        guard let overlay = overlayPanel, let container = pillContainer else { return }
        container.alphaValue = 0.0
        overlay.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            container.animator().alphaValue = 1.0
        }
        startTracking()
    }

    func hide() {
        stopTracking()
        guard let overlay = overlayPanel, let container = pillContainer else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.18
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            container.animator().alphaValue = 0.0
        }, completionHandler: {
            if !AppState.shared.isWaiting {
                overlay.orderOut(nil)
            }
        })
    }

    private func buildOverlay(frame: NSRect) {
        let panel = NSPanel(
            contentRect: frame,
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

        let root = NSView(frame: NSRect(origin: .zero, size: frame.size))
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = root

        // Layer-backed frosted capsule subview — moved purely via CALayer.position on the GPU
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 240, height: 38))
        container.wantsLayer = true
        container.layer?.anchorPoint = CGPoint(x: 0, y: 0)
        container.layer?.masksToBounds = true
        container.layer?.cornerRadius = 19
        container.layer?.borderWidth = 0.75
        container.layer?.borderColor = NSColor.white.withAlphaComponent(0.15).cgColor

        let blur = NSVisualEffectView(frame: container.bounds)
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.autoresizingMask = [.width, .height]

        let tint = NSView(frame: container.bounds)
        tint.wantsLayer = true
        tint.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.24).cgColor
        tint.autoresizingMask = [.width, .height]

        let hosting = NSHostingView(rootView: CursorPillView(state: AppState.shared))
        hosting.frame = container.bounds
        hosting.autoresizingMask = [.width, .height]

        container.addSubview(blur)
        container.addSubview(tint)
        container.addSubview(hosting)
        root.addSubview(container)

        self.overlayPanel = panel
        self.pillContainer = container
        self.blurView = blur
        self.hostingView = hosting
        self.activeScreenFrame = frame

        // Recompute pill width ONLY when text content changes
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
                self?.refreshPillSize()
            }
        }
        .store(in: &cancellables)
    }

    private func refreshScreenCache() {
        cachedScreens = NSScreen.screens.map { ($0.frame, $0.visibleFrame) }
    }

    private func refreshPillSize() {
        guard let hosting = hostingView, let container = pillContainer else { return }
        let size = hosting.fittingSize
        guard size.width > 10 && size.height > 10 else { return }
        if abs(size.width - cachedSize.width) > 1 || abs(size.height - cachedSize.height) > 1 {
            cachedSize = size
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            container.setFrameSize(size)
            container.layer?.cornerRadius = size.height / 2.0
            CATransaction.commit()
            movePillInstantly(toGlobalMouse: NSEvent.mouseLocation)
        }
    }

    private func startTracking() {
        stopTracking()
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged]

        globalMoveMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
            self?.movePillInstantly(toGlobalMouse: NSEvent.mouseLocation)
        }
        localMoveMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            self?.movePillInstantly(toGlobalMouse: NSEvent.mouseLocation)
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

    @inline(__always)
    private func movePillInstantly(toGlobalMouse mouse: NSPoint) {
        let t0 = CFAbsoluteTimeGetCurrent()
        guard let container = pillContainer else { return }

        // Only switch overlay window if cursor crossed onto a different monitor
        if !activeScreenFrame.contains(mouse),
           let newScreen = cachedScreens.first(where: { $0.frame.contains(mouse) }) {
            activeScreenFrame = newScreen.frame
            activeVisibleFrame = newScreen.visible
            overlayPanel?.setFrame(newScreen.frame, display: false)
        }

        let w = cachedSize.width
        let h = cachedSize.height

        var gx = mouse.x + 18
        var gy = mouse.y - h - 14

        if gx + w > activeVisibleFrame.maxX - 10 {
            gx = mouse.x - w - 16
        }
        if gy < activeVisibleFrame.minY + 10 {
            gy = mouse.y + 18
        }

        // Convert global screen point to local overlay coordinates
        let lx = gx - activeScreenFrame.origin.x
        let ly = gy - activeScreenFrame.origin.y

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        container.layer?.position = CGPoint(x: lx, y: ly)
        CATransaction.commit()

        let elapsedUs = (CFAbsoluteTimeGetCurrent() - t0) * 1_000_000.0
        PerfMetrics.shared.recordMove(microseconds: elapsedUs)
    }
}
