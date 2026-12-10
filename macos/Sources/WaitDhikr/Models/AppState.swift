import Foundation
import Combine
import AppKit
import ApplicationServices
import ServiceManagement

enum WaitDepthStage: Int {
    case shortTasbih = 0   // 0–12s
    case deeperDua = 1     // 12–22s
    case dailyAyah = 2     // 22s+ or 30m+ unbroken work
}

final class AppState: ObservableObject {
    static let shared = AppState()

    // Active wait session state (waitElapsedSeconds is intentionally NOT @Published to avoid 1Hz SwiftUI re-renders)
    @Published var isWaiting: Bool = false
    @Published var waitLabel: String = "AI is thinking"
    @Published var currentWaitDhikrIndex: Int = 0
    @Published var currentWaitClickCount: Int = 0
    @Published var waitDepthStage: WaitDepthStage = .shortTasbih
    @Published var showAyahInPill: Bool = false
    @Published var preSalahHint: SalahHorizonHint? = nil
    private(set) var waitElapsedSeconds: Int = 0

    // Settings (minimal & contextual — no dropdowns)
    @Published var desktopAppWatcherEnabled: Bool = true
    @Published var mouseClickDhikrEnabled: Bool = true
    @Published var subtleChimeEnabled: Bool = false {
        didSet { savePreferences() }
    }
    @Published var launchAtLoginEnabled: Bool = false
    @Published var hasCompletedOnboarding: Bool = false {
        didSet { savePreferences() }
    }
    @Published var clicksPerDhikr: Int = 12
    @Published var eyeResetIntervalMinutes: Int = 35
    @Published var eyeResetAutoEnabled: Bool = true

    // Eye & Breath Reset overlay state
    @Published var isShowingEyeReset: Bool = false
    @Published var eyeResetSecondsLeft: Int = 20
    @Published var eyeResetShowsAyah: Bool = false

    // Calm Barakah Reclaimed stats (today)
    @Published var reclaimedSecondsToday: Int = 0
    @Published var remembrancesToday: Int = 0
    @Published var resetsToday: Int = 0
    @Published var waitsReclaimedToday: Int = 0

    // Accessibility permission state
    @Published var accessibilityGranted: Bool = false

    // Local hook server status
    @Published var hookServerRunning: Bool = false
    let hookPort: UInt16 = 47831

    private var waitTimer: Timer?
    private var eyeResetTimer: Timer?
    private var clickCounter: Int = 0
    private var lastBreakDate: Date = Date()

    var activePhrases: [DhikrPhrase] {
        switch waitDepthStage {
        case .shortTasbih:
            return ContextualDhikr.shortPhrases()
        case .deeperDua, .dailyAyah:
            return ContextualDhikr.deeperPhrases()
        }
    }

    var currentPhrase: DhikrPhrase {
        let phrases = activePhrases
        return phrases[currentWaitDhikrIndex % phrases.count]
    }

    var ayahOfTheDay: DailyAyah {
        ContextualDhikr.ayahOfTheDay()
    }

    /// True if user has worked 30+ minutes without a reset.
    var isLongUnbrokenSession: Bool {
        Date().timeIntervalSince(lastBreakDate) >= 30 * 60
    }

    var onClickDhikrTriggered: ((DhikrPhrase) -> Void)?
    var onWaitStateChanged: ((Bool) -> Void)?
    var onEyeResetStateChanged: ((Bool) -> Void)?
    var onAccessibilityGranted: (() -> Void)?

    private init() {
        loadPreferences()
        loadStats()
        refreshAccessibilityStatus()
        refreshLaunchAtLoginStatus()
        refreshPreSalahHint()
    }

    func refreshPreSalahHint() {
        let hint = PrayerTimeEstimator.quietHorizonHint()
        DispatchQueue.main.async {
            if self.preSalahHint != hint {
                self.preSalahHint = hint
            }
        }
    }

    func refreshAccessibilityStatus() {
        let trusted = AXIsProcessTrusted()
        DispatchQueue.main.async {
            let wasTrusted = self.accessibilityGranted
            if self.accessibilityGranted != trusted {
                self.accessibilityGranted = trusted
            }
            if !wasTrusted && trusted {
                self.onAccessibilityGranted?()
            }
        }
    }

    func refreshLaunchAtLoginStatus() {
        if #available(macOS 13.0, *) {
            launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
            } catch {
                launchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
            }
        }
    }

    /// Safely merges WaitDhikr's Claude Code hooks into ~/.claude/settings.json without overwriting existing config.
    func installClaudeCodeHook() -> String {
        let fm = FileManager.default
        let claudeDir = fm.homeDirectoryForCurrentUser.appendingPathComponent(".claude", isDirectory: true)
        let settingsURL = claudeDir.appendingPathComponent("settings.json")

        do {
            try fm.createDirectory(at: claudeDir, withIntermediateDirectories: true)
            var root: [String: Any] = [:]
            if fm.fileExists(atPath: settingsURL.path),
               let data = try? Data(contentsOf: settingsURL),
               let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                root = parsed
            }

            var hooks = (root["hooks"] as? [String: Any]) ?? [:]
            let startCmd = "curl -s 'http://127.0.0.1:47831/start?label=Claude' >/dev/null || true"
            let stopCmd = "curl -s 'http://127.0.0.1:47831/stop' >/dev/null || true"

            let existingJSON = (try? String(contentsOf: settingsURL, encoding: .utf8)) ?? ""
            if existingJSON.contains("127.0.0.1:47831/start") {
                return "Claude hook active"
            }

            var promptHooks = (hooks["UserPromptSubmit"] as? [[String: Any]]) ?? []
            promptHooks.append(["hooks": [["type": "command", "command": startCmd]]])
            hooks["UserPromptSubmit"] = promptHooks

            var stopHooks = (hooks["Stop"] as? [[String: Any]]) ?? []
            stopHooks.append(["hooks": [["type": "command", "command": stopCmd]]])
            hooks["Stop"] = stopHooks

            root["hooks"] = hooks
            let outData = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
            try outData.write(to: settingsURL, options: .atomic)
            return "Claude hook installed"
        } catch {
            return "Could not write ~/.claude/settings.json"
        }
    }

    func playSubtleChimeIfEnabled() {
        guard subtleChimeEnabled else { return }
        if let sound = NSSound(named: NSSound.Name("Tink")) {
            sound.volume = 0.16
            sound.play()
        }
    }

    func startWaiting(label: String = "AI is thinking") {
        DispatchQueue.main.async {
            self.waitLabel = label
            self.preSalahHint = PrayerTimeEstimator.quietHorizonHint()
            if !self.isWaiting {
                self.isWaiting = true
                self.waitElapsedSeconds = 0
                self.currentWaitClickCount = 0
                if self.isLongUnbrokenSession {
                    self.waitDepthStage = .dailyAyah
                    self.showAyahInPill = true
                } else {
                    self.waitDepthStage = .shortTasbih
                    self.showAyahInPill = false
                }
                self.currentWaitDhikrIndex = Int.random(in: 0..<max(self.activePhrases.count, 1))
                self.onWaitStateChanged?(true)
                self.startWaitTimer()
            }
        }
    }

    func stopWaiting() {
        DispatchQueue.main.async {
            guard self.isWaiting else { return }
            self.isWaiting = false
            self.showAyahInPill = false
            self.waitDepthStage = .shortTasbih
            self.waitTimer?.invalidate()
            self.waitTimer = nil
            self.waitsReclaimedToday += 1
            self.reclaimedSecondsToday += max(self.waitElapsedSeconds, 1)
            self.remembrancesToday += max(self.currentWaitClickCount, 1)
            self.saveStats()
            self.playSubtleChimeIfEnabled()
            self.onWaitStateChanged?(false)
        }
    }

    func registerGlobalClick() {
        DispatchQueue.main.async {
            if self.isWaiting {
                let phrases = self.activePhrases
                self.currentWaitClickCount += 1
                self.remembrancesToday += 1
                if self.showAyahInPill {
                    self.showAyahInPill = false
                    self.waitDepthStage = .shortTasbih
                }
                self.currentWaitDhikrIndex = (self.currentWaitDhikrIndex + 1) % max(phrases.count, 1)
                self.saveStats()
                return
            }

            guard self.mouseClickDhikrEnabled else { return }
            self.clickCounter += 1
            if self.clickCounter >= self.clicksPerDhikr {
                self.clickCounter = 0
                let phrases = ContextualDhikr.shortPhrases()
                let phrase = phrases[self.remembrancesToday % max(phrases.count, 1)]
                self.remembrancesToday += 1
                self.saveStats()
                self.onClickDhikrTriggered?(phrase)
            }
        }
    }

    func startEyeBreathReset(duration: Int = 20, showAyah: Bool? = nil) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.eyeResetSecondsLeft = duration
            self.eyeResetShowsAyah = showAyah ?? (self.isLongUnbrokenSession || self.resetsToday % 2 == 0)
            self.isShowingEyeReset = true
            self.lastBreakDate = Date()
            self.onEyeResetStateChanged?(true)
            self.eyeResetTimer?.invalidate()
            self.eyeResetTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
                guard let self = self else {
                    timer.invalidate()
                    return
                }
                if self.eyeResetSecondsLeft > 1 {
                    self.eyeResetSecondsLeft -= 1
                } else {
                    self.finishEyeBreathReset(completed: true)
                }
            }
        }
    }

    func finishEyeBreathReset(completed: Bool) {
        DispatchQueue.main.async {
            self.eyeResetTimer?.invalidate()
            self.eyeResetTimer = nil
            guard self.isShowingEyeReset else { return }
            self.isShowingEyeReset = false
            self.lastBreakDate = Date()
            if completed {
                self.resetsToday += 1
                self.reclaimedSecondsToday += 20
                self.remembrancesToday += 1
                self.saveStats()
                self.playSubtleChimeIfEnabled()
            }
            self.onEyeResetStateChanged?(false)
        }
    }

    private func startWaitTimer() {
        waitTimer?.invalidate()
        waitTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, self.isWaiting else { return }
            self.waitElapsedSeconds += 1

            // Duration-aware spiritual depth: 0-12s Tasbih -> 12-22s Deeper Dua -> 22s+ Ayah of the Day
            if self.waitElapsedSeconds == 12 && !self.showAyahInPill {
                self.waitDepthStage = .deeperDua
                self.currentWaitDhikrIndex = 0
            } else if self.waitElapsedSeconds == 22 {
                self.waitDepthStage = .dailyAyah
                self.showAyahInPill = true
            } else if self.waitElapsedSeconds % 6 == 0 && !self.showAyahInPill {
                self.currentWaitDhikrIndex = (self.currentWaitDhikrIndex + 1) % max(self.activePhrases.count, 1)
            }
        }
    }

    private func loadPreferences() {
        subtleChimeEnabled = UserDefaults.standard.bool(forKey: "wd_subtle_chime")
        hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "wd_onboarding_done")
    }

    private func savePreferences() {
        UserDefaults.standard.set(subtleChimeEnabled, forKey: "wd_subtle_chime")
        UserDefaults.standard.set(hasCompletedOnboarding, forKey: "wd_onboarding_done")
    }

    private func loadStats() {
        let defaults = UserDefaults.standard
        let todayKey = Self.todayDateKey()
        if defaults.string(forKey: "wd_stats_date") == todayKey {
            reclaimedSecondsToday = defaults.integer(forKey: "wd_reclaimed_seconds")
            remembrancesToday = defaults.integer(forKey: "wd_remembrances")
            resetsToday = defaults.integer(forKey: "wd_resets")
            waitsReclaimedToday = defaults.integer(forKey: "wd_waits_reclaimed")
        }
    }

    private func saveStats() {
        let defaults = UserDefaults.standard
        defaults.set(Self.todayDateKey(), forKey: "wd_stats_date")
        defaults.set(reclaimedSecondsToday, forKey: "wd_reclaimed_seconds")
        defaults.set(remembrancesToday, forKey: "wd_remembrances")
        defaults.set(resetsToday, forKey: "wd_resets")
        defaults.set(waitsReclaimedToday, forKey: "wd_waits_reclaimed")
    }

    private static func todayDateKey() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
}
