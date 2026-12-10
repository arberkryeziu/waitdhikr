import Cocoa
import Foundation

/// Zero-config Terminal & IDE build auto-detector.
/// - Sleeps at 0.0% CPU unless a Terminal or IDE (Terminal, iTerm2, Warp, Ghostty, Xcode, Cursor, VS Code) is frontmost.
/// - Detects long-running compilers/bundlers (xcodebuild, swift-frontend, cargo, rustc, docker, vite, tsc, wrangler, gradle, pytest).
/// - Requires a build process to persist >= 2 ticks (~2.4s) so fast commands never flash the pill.
final class BuildProcessWatcher {
    private let workerQueue = DispatchQueue(label: "dev.waitdhikr.buildwatcher", qos: .utility)
    private var pollTimer: DispatchSourceTimer?
    private var workspaceObserver: NSObjectProtocol?

    private var activeDevApp: String?
    private var consecutiveBusyTicks = 0
    private var consecutiveIdleTicks = 0
    private var triggeredWait = false

    private let devApps: [(match: String, label: String)] = [
        ("terminal", "Terminal Build"),
        ("iterm", "Terminal Build"),
        ("warp", "Terminal Build"),
        ("ghostty", "Terminal Build"),
        ("alacritty", "Terminal Build"),
        ("xcode", "Xcode Build"),
        ("cursor", "Build"),
        ("code", "Build")
    ]

    private let buildTools: Set<String> = [
        "xcodebuild",
        "swift-frontend",
        "cargo",
        "rustc",
        "docker",
        "docker-buildx",
        "tsc",
        "vite",
        "webpack",
        "esbuild",
        "gradle",
        "mvn",
        "pytest",
        "wrangler"
    ]

    func start() {
        stop()
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleFrontmostChanged()
        }
        handleFrontmostChanged()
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

    private func handleFrontmostChanged() {
        let front = NSWorkspace.shared.frontmostApplication
        let name = (front?.localizedName ?? "").lowercased()
        let bundle = (front?.bundleIdentifier ?? "").lowercased()
        let matched = devApps.first(where: { name.contains($0.match) || bundle.contains($0.match) })

        workerQueue.async { [weak self] in
            guard let self = self else { return }
            if let matched = matched {
                self.activeDevApp = matched.label
                self.startTimerLocked()
            } else {
                self.activeDevApp = nil
                self.consecutiveBusyTicks = 0
                self.consecutiveIdleTicks = 0
                self.stopTimerLocked()
                if self.triggeredWait {
                    self.triggeredWait = false
                    AppState.shared.stopWaiting()
                }
            }
        }
    }

    private func startTimerLocked() {
        guard pollTimer == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: workerQueue)
        timer.schedule(deadline: .now() + 1.0, repeating: 1.2, leeway: .milliseconds(200))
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
        guard AppState.shared.desktopAppWatcherEnabled, let label = activeDevApp else { return }
        let building = isBuildProcessRunning()

        if building {
            consecutiveIdleTicks = 0
            consecutiveBusyTicks += 1
            if consecutiveBusyTicks >= 2 && !triggeredWait && !AppState.shared.isWaiting {
                triggeredWait = true
                AppState.shared.startWaiting(label: label)
            }
        } else {
            consecutiveBusyTicks = 0
            if triggeredWait {
                consecutiveIdleTicks += 1
                if consecutiveIdleTicks >= 2 {
                    consecutiveIdleTicks = 0
                    triggeredWait = false
                    AppState.shared.stopWaiting()
                }
            }
        }
    }

    private func isBuildProcessRunning() -> Bool {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/ps")
        task.arguments = ["-ax", "-o", "comm="]
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = FileHandle.nullDevice
        do {
            try task.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            guard let output = String(data: data, encoding: .utf8) else { return false }
            for line in output.split(separator: "\n") {
                let raw = line.trimmingCharacters(in: .whitespaces)
                let base = (raw as NSString).lastPathComponent.lowercased()
                if buildTools.contains(base) {
                    return true
                }
            }
        } catch {
            return false
        }
        return false
    }
}
