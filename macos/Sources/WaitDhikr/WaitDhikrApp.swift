import SwiftUI
import AppKit

final class WaitDhikrCoordinator: ObservableObject {
    let state = AppState.shared
    let hookServer = LocalHookServer(port: 47831)
    let mouseMonitor = MouseMonitor()
    let desktopWatcher = DesktopAIWatcher()
    let buildWatcher = BuildProcessWatcher()
    let resetScheduler = ResetScheduler()
    let cursorPill = CursorPillController()
    let clickFloat = ClickFloatController()
    let eyeOverlay = EyeBreathOverlayController()
    private var hotkeyMonitor: Any?

    init() {
        state.onWaitStateChanged = { [weak self] waiting in
            if waiting {
                self?.cursorPill.show()
            } else {
                self?.cursorPill.hide()
            }
        }

        state.onClickDhikrTriggered = { [weak self] phrase in
            self?.clickFloat.showNearCursor(phrase: phrase)
        }

        state.onEyeResetStateChanged = { [weak self] showing in
            if showing {
                self?.eyeOverlay.show()
            } else {
                self?.eyeOverlay.hide()
            }
        }

        state.onAccessibilityGranted = { [weak self] in
            self?.mouseMonitor.start()
        }

        // Global Option+D hotkey to toggle cursor pill in any Mac app
        hotkeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { event in
            if event.modifierFlags.contains(.option) && event.keyCode == 2 { // 'D' key
                if AppState.shared.isWaiting {
                    AppState.shared.stopWaiting()
                } else {
                    AppState.shared.startWaiting(label: "Remembrance")
                }
            }
        }

        hookServer.onDebugRequest = { [weak self] in
            self?.desktopWatcher.debugFrontmostApp() ?? "unavailable"
        }

        hookServer.start()
        mouseMonitor.start()
        desktopWatcher.start()
        buildWatcher.start()
        resetScheduler.start()
    }
}

@main
struct WaitDhikrApp: App {
    @StateObject private var coordinator = WaitDhikrCoordinator()

    init() {
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(
                state: coordinator.state,
                onOpenAccessibility: {
                    coordinator.mouseMonitor.openAccessibilitySettings()
                }
            )
        } label: {
            Image(systemName: coordinator.state.isWaiting ? "moon.stars.fill" : "moon.stars")
        }
        .menuBarExtraStyle(.window)
    }
}
