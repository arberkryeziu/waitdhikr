import Cocoa
import ApplicationServices

final class MouseMonitor {
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?

    func checkAccessibility(prompt: Bool = false) -> Bool {
        let options: NSDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt]
        let trusted = AXIsProcessTrustedWithOptions(options)
        DispatchQueue.main.async {
            AppState.shared.accessibilityGranted = trusted
        }
        return trusted
    }

    func start() {
        stop()
        _ = checkAccessibility(prompt: false)

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { _ in
            AppState.shared.registerGlobalClick()
        }

        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { event in
            AppState.shared.registerGlobalClick()
            return event
        }
    }

    func stop() {
        if let monitor = globalClickMonitor {
            NSEvent.removeMonitor(monitor)
            globalClickMonitor = nil
        }
        if let monitor = localClickMonitor {
            NSEvent.removeMonitor(monitor)
            localClickMonitor = nil
        }
    }

    func openAccessibilitySettings() {
        _ = checkAccessibility(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
