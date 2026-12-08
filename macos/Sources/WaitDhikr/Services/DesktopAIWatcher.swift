import Cocoa
import ApplicationServices

/// Lightweight macOS Accessibility watcher for native AI desktop apps:
/// Replit Desktop, Claude Desktop, ChatGPT Desktop, and Cursor.
/// Scans only when a supported app is frontmost (low CPU, depth-bounded).
final class DesktopAIWatcher {
    private var timer: Timer?
    private var lastDetectedByWatcher = false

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

    func start() {
        stop()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.poll()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func poll() {
        let state = AppState.shared
        // Re-check trust live so granting Accessibility takes effect without restarting
        let trusted = AXIsProcessTrusted()
        if state.accessibilityGranted != trusted {
            DispatchQueue.main.async { state.accessibilityGranted = trusted }
        }
        guard state.desktopAppWatcherEnabled, trusted else { return }

        guard let frontApp = NSWorkspace.shared.frontmostApplication else { return }
        let name = (frontApp.localizedName ?? "").lowercased()
        let bundle = (frontApp.bundleIdentifier ?? "").lowercased()

        guard let matched = supportedApps.first(where: { name.contains($0.match) || bundle.contains($0.match) }) else {
            return
        }

        guard let windowElement = mainWindow(for: frontApp) else { return }

        visitedCount = 0
        let busy = containsStopButton(in: windowElement, depth: 0, maxDepth: 24, visited: &visitedCount)
        visitedCount = 0

        if busy && !state.isWaiting {
            lastDetectedByWatcher = true
            state.startWaiting(label: matched.label)
        } else if !busy && lastDetectedByWatcher && state.isWaiting {
            lastDetectedByWatcher = false
            state.stopWaiting()
        }
    }

    func debugFrontmostApp() -> String {
        let trusted = AXIsProcessTrusted()
        guard let frontApp = NSWorkspace.shared.frontmostApplication else {
            return "trusted=\(trusted) | no frontmost app"
        }
        let header = "trusted=\(trusted) | app=\(frontApp.localizedName ?? "?") (\(frontApp.bundleIdentifier ?? "?"))"
        guard trusted else {
            return "\(header)\nGrant Accessibility to WaitDhikr in System Settings -> Privacy & Security -> Accessibility (toggle off & back on after rebuilding)."
        }
        guard let win = mainWindow(for: frontApp) else {
            return "\(header)\nNo AX window returned."
        }
        var lines: [String] = [header]
        var count = 0
        collectDebugButtons(win, depth: 0, maxDepth: 26, visited: &count, lines: &lines)
        lines.append("scanned=\(count) nodes")
        return lines.joined(separator: "\n")
    }

    private func mainWindow(for app: NSRunningApplication) -> AXUIElement? {
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)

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

    private var visitedCount = 0
    private let maxNodesPerScan = 1200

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
