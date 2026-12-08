#!/usr/bin/env swift
import Cocoa
import ApplicationServices

// Wait 3 seconds so you can switch to Replit Desktop or Claude Desktop while it is generating.
print("Switch to Replit Desktop or Claude Desktop while generating (scanning in 3s)...")
Thread.sleep(forTimeInterval: 3.0)

guard let app = NSWorkspace.shared.frontmostApplication else {
    print("No frontmost app found.")
    exit(1)
}
print("Frontmost app: \(app.localizedName ?? "?") (\(app.bundleIdentifier ?? "?"))")

let appEl = AXUIElementCreateApplication(app.processIdentifier)
AXUIElementSetAttributeValue(appEl, "AXManualAccessibility" as CFString, kCFBooleanTrue)

var winRef: CFTypeRef?
guard AXUIElementCopyAttributeValue(appEl, kAXFocusedWindowAttribute as CFString, &winRef) == .success,
      let win = winRef else {
    print("Could not read focused window. Ensure Terminal has Accessibility permission.")
    exit(1)
}

func strAttr(_ el: AXUIElement, _ attr: CFString) -> String {
    var ref: CFTypeRef?
    guard AXUIElementCopyAttributeValue(el, attr, &ref) == .success, let s = ref as? String else { return "" }
    return s
}

var visited = 0
func dump(_ el: AXUIElement, depth: Int) {
    guard depth <= 26, visited < 2000 else { return }
    visited += 1
    let role = strAttr(el, kAXRoleAttribute as CFString)
    let title = strAttr(el, kAXTitleAttribute as CFString)
    let desc = strAttr(el, kAXDescriptionAttribute as CFString)
    let help = strAttr(el, kAXHelpAttribute as CFString)
    let combined = "\(title) \(desc) \(help)".lowercased()
    if role == "AXButton" || combined.contains("stop") || combined.contains("cancel") || combined.contains("pause") || combined.contains("think") || combined.contains("work") {
        if !title.isEmpty || !desc.isEmpty || !help.isEmpty {
            print("[d=\(depth)] role=\(role) | title=\"\(title)\" | desc=\"\(desc)\" | help=\"\(help)\"")
        }
    }
    var childrenRef: CFTypeRef?
    if AXUIElementCopyAttributeValue(el, kAXChildrenAttribute as CFString, &childrenRef) == .success,
       let children = childrenRef as? [AXUIElement] {
        for c in children { dump(c, depth: depth + 1) }
    }
}

dump(win as! AXUIElement, depth: 0)
print("Done (scanned \(visited) nodes).")
