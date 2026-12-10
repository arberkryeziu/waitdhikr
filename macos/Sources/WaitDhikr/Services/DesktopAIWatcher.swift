import Cocoa
import ApplicationServices

/// High-performance, off-main-thread Accessibility watcher for native AI desktop apps:
/// Replit Desktop, Claude Desktop, ChatGPT Desktop, and Cursor.
/// - Runs all AX IPC on a dedicated `.utility` background queue (zero main-thread stalls).
/// - Sleeps at 0.0% CPU whenever a non-AI app is frontmost (driven by NSWorkspace notifications).
/// - Sends AXManualAccessibility once per PID.
/// - Uses 2-tick hysteresis debounce so Electron DOM re-renders never flicker the pill.
final class DesktopAIWatcher {
    private let workerQueue = DispatchQueue(label: "dev.waitdhikr.axwatcher", qos: .utility)
    private var pollTimer: DispatchSourceTimer?
    private var workspaceObserver: NSObjectProtocol?

    private var activeAppPID: pid_t?
    private var activeAppLabel: String?
    private var manualAXEnabledPIDs: Set<pid_t> = []
    private var lastDetectedByWatcher = false
    private var consecutiveIdleScans = 0
    private let idleHysteresisThreshold = 2

    private let supportedApps: [(match: String, label: String)] = [
        ("replit", "Replit"),
        ("claude", "Claude"),
        ("chatgpt", "ChatGPT"),
        ("cursor", "Cursor")
    ]

    private let stopKeywords = [
        "stop",
        "stop generating",
        "stop response",
        "cancel",
        "pause"
    ]

    private let maxNodesPerScan = 1200

    func start() {
        stop()

        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleFrontmostAppChanged()
        }

        handleFrontmostAppChanged()
    }

    func stop() {
        if let obs = workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
            workspaceObserver = nil
        }
        workerQueue.async { [weak self] in
            self?.stopTimerLocked()
        }
    }

    private func handleFrontmostAppChanged() {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else {
            workerQueue.async { [weak self] in
                self?.activeAppPID = nil
                self?.activeAppLabel = nil
                self?.stopTimerLocked()
            }
            return
        }

        let name = (frontApp.localizedName ?? "").lowercased()
        let bundle = (frontApp.bundleIdentifier ?? "").lowercased()
        let matched = supportedApps.first(where: { name.contains($0.match) || bundle.contains($0.match) })

        let pid = frontApp.processIdentifier
        workerQueue.async { [weak self] in
            guard let self = self else { return }
            if let matched = matched {
                self.activeAppPID = pid
                self.activeAppLabel = matched.label
                self.consecutiveIdleScans = 0
                self.startTimerLocked()
            } else {
                self.activeAppPID = nil
                self.activeAppLabel = nil
                self.stopTimerLocked()
                if self.lastDetectedByWatcher {
                    self.lastDetectedByWatcher = false
                    AppState.shared.stopWaiting()
                }
            }
        }
    }

    private func startTimerLocked() {
        guard pollTimer == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: workerQueue)
        timer.schedule(deadline: .now() + 0.25, repeating: 0.65, leeway: .milliseconds(100))
        timer.setEventHandler { [weak self] in
            self?.pollOnWorkerQueue()
        }
        pollTimer = timer
        timer.resume()
    }

    private func stopTimerLocked() {
        pollTimer?.cancel()
        pollTimer = nil
    }

    private func pollOnWorkerQueue() {
        let trusted = AXIsProcessTrusted()
        if AppState.shared.accessibilityGranted != trusted {
            AppState.shared.refreshAccessibilityStatus()
        }
        guard trusted, AppState.shared.desktopAppWatcherEnabled else { return }
        guard let pid = activeAppPID, let label = activeAppLabel else { return }

        guard let windowElement = mainWindow(forPID: pid) else { return }

        let t0 = CFAbsoluteTimeGetCurrent()
        var visited = 0
        let busy = containsStopButton(in: windowElement, depth: 0, maxDepth: 24, visited: &visited)
        PerfMetrics.shared.recordAXScan(milliseconds: (CFAbsoluteTimeGetCurrent() - t0) * 1000.0)

        if busy {
            consecutiveIdleScans = 0
            if !lastDetectedByWatcher {
                lastDetectedByWatcher = true
                AppState.shared.startWaiting(label: label)
            }
        } else if lastDetectedByWatcher {
            consecutiveIdleScans += 1
            if consecutiveIdleScans >= idleHysteresisThreshold {
                consecutiveIdleScans = 0
                lastDetectedByWatcher = false
                AppState.shared.stopWaiting()
            }
        }
    }

    func debugFrontmostApp() -> String {
        let trusted = AXIsProcessTrusted()
        guard let frontApp = NSWorkspace.shared.frontmostApplication else {
            return "trusted=\(trusted) | no frontmost app"
        }
        let header = "trusted=\(trusted) | app=\(frontApp.localizedName ?? "?") (\(frontApp.bundleIdentifier ?? "?"))"
        guard trusted else {
            return "\(header)\nGrant Accessibility to WaitDhikr in System Settings -> Privacy & Security -> Accessibility."
        }
        guard let win = mainWindow(forPID: frontApp.processIdentifier) else {
            return "\(header)\nNo AX window returned."
        }
        var lines: [String] = [header]
        var count = 0
        collectDebugButtons(win, depth: 0, maxDepth: 26, visited: &count, lines: &lines)
        lines.append("scanned=\(count) nodes")
        return lines.joined(separator: "\n")
    }

    private func mainWindow(forPID pid: pid_t) -> AXUIElement? {
        let appElement = AXUIElementCreateApplication(pid)
        if !manualAXEnabledPIDs.contains(pid) {
            AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            manualAXEnabledPIDs.insert(pid)
        }

        var focusedWindow: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedWindow) == .success,
           let winRef = focusedWindow {
            return (winRef as! AXUIElement)
        }

        var windowsRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef) == .success,
           let windows = windowsRef as? [AXUIElement],
           let first = windows.first {
            return first
        }
        return nil
    }

    private func collectDebugButtons(_ el: AXUIElement, depth: Int, maxDepth: Int, visited: inout Int, lines: inout [String]) {
        guard depth <= maxDepth, visited < 1500 else { return }
        visited += 1
        let role = stringAttribute(el, kAXRoleAttribute as CFString) ?? ""
        let title = stringAttribute(el, kAXTitleAttribute as CFString) ?? ""
        let desc = stringAttribute(el, kAXDescriptionAttribute as CFString) ?? ""
        let help = stringAttribute(el, kAXHelpAttribute as CFString) ?? ""
        let combined = "\(title) \(desc) \(help)".lowercased()
        if role == "AXButton" || combined.contains("stop") || combined.contains("cancel") || combined.contains("pause") || combined.contains("think") || combined.contains("work") {
            if !title.isEmpty || !desc.isEmpty || !help.isEmpty {
                lines.append("[d=\(depth)] role=\(role) | title=\"\(title)\" | desc=\"\(desc)\" | help=\"\(help)\"")
            }
        }
        var childrenRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(el, kAXChildrenAttribute as CFString, &childrenRef) == .success,
           let children = childrenRef as? [AXUIElement] {
            for c in children {
                if visited >= 1500 { break }
                collectDebugButtons(c, depth: depth + 1, maxDepth: maxDepth, visited: &visited, lines: &lines)
            }
        }
    }

    private func containsStopButton(in element: AXUIElement, depth: Int, maxDepth: Int, visited: inout Int) -> Bool {
        guard depth <= maxDepth, visited < maxNodesPerScan else { return false }
        visited += 1

        if isStopButton(element) {
            return true
        }

        var childrenRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenRef) == .success,
              let children = childrenRef as? [AXUIElement] else {
            return false
        }

        for child in children {
            if visited >= maxNodesPerScan { break }
            if containsStopButton(in: child, depth: depth + 1, maxDepth: maxDepth, visited: &visited) {
                return true
            }
        }
        return false
    }

    private func isStopButton(_ element: AXUIElement) -> Bool {
        var roleRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef) == .success,
              let role = roleRef as? String,
              role == kAXButtonRole as String else {
            return false
        }

        let title = stringAttribute(element, kAXTitleAttribute as CFString)?.lowercased() ?? ""
        let desc = stringAttribute(element, kAXDescriptionAttribute as CFString)?.lowercased() ?? ""
        let combined = "\(title) \(desc)"

        for keyword in stopKeywords {
            if title == keyword || desc == keyword || combined.contains("stop generating") || combined.contains("stop response") || combined.contains("stop agent") {
                return true
            }
        }
        return false
    }

    private func stringAttribute(_ element: AXUIElement, _ attr: CFString) -> String? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attr, &ref) == .success else { return nil }
        return ref as? String
    }
}
