import Foundation
import Combine
import AppKit
import ApplicationServices

final class AppState: ObservableObject {
    static let shared = AppState()

    // Active wait session state
    @Published var isWaiting: Bool = false
    @Published var waitLabel: String = "AI is thinking"
    @Published var waitElapsedSeconds: Int = 0
    @Published var currentWaitDhikrIndex: Int = 0
    @Published var currentWaitClickCount: Int = 0
    @Published var showAyahInPill: Bool = false

    // Settings (minimal & contextual — no dropdowns)
    @Published var desktopAppWatcherEnabled: Bool = true
    @Published var mouseClickDhikrEnabled: Bool = true
    @Published var subtleChimeEnabled: Bool = false {
        didSet { savePreferences() }
    }
    @Published var hasCompletedOnboarding: Bool = false {
        didSet { savePreferences() }
    }
    @Published var clicksPerDhikr: Int = 12
    @Published var eyeResetIntervalMinutes: Int = 35
    @Published var eyeResetAutoEnabled: Bool = true

    // Eye & Breath Reset overlay state (surfaces Ayah of the Day on long work sessions)
    @Published var isShowingEyeReset: Bool = false
    @Published var eyeResetSecondsLeft: Int = 20
    @Published var eyeResetShowsAyah: Bool = false

    // Calm Barakah Reclaimed stats (today)
    @Published var reclaimedSecondsToday: Int = 0
    @Published var remembrancesToday: Int = 0
    @Published var resetsToday: Int = 0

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
        ContextualDhikr.phrases()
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
    }

    func refreshAccessibilityStatus() {
        let trusted = AXIsProcessTrusted()
        DispatchQueue.main.async {
            let wasTrusted = self.accessibilityGranted
            self.accessibilityGranted = trusted
            if !wasTrusted && trusted {
                self.onAccessibilityGranted?()
            }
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
            if !self.isWaiting {
                self.isWaiting = true
                self.waitElapsedSeconds = 0
                self.currentWaitClickCount = 0
                self.showAyahInPill = self.isLongUnbrokenSession
                self.currentWaitDhikrIndex = Int.random(in: 0..<self.activePhrases.count)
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
            self.waitTimer?.invalidate()
            self.waitTimer = nil
            self.reclaimedSecondsToday += max(self.waitElapsedSeconds, 1)
            self.remembrancesToday += max(self.currentWaitClickCount, 1)
            self.saveStats()
            self.playSubtleChimeIfEnabled()
            self.onWaitStateChanged?(false)
        }
    }

    func registerGlobalClick() {
        DispatchQueue.main.async {
            let phrases = self.activePhrases
            if self.isWaiting {
                self.currentWaitClickCount += 1
                self.remembrancesToday += 1
                self.showAyahInPill = false
                self.currentWaitDhikrIndex = (self.currentWaitDhikrIndex + 1) % phrases.count
                self.saveStats()
                return
            }

            guard self.mouseClickDhikrEnabled else { return }
            self.clickCounter += 1
            if self.clickCounter >= self.clicksPerDhikr {
                self.clickCounter = 0
                let phrase = phrases[self.remembrancesToday % phrases.count]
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
            // After 20s of a long AI/build wait, gently surface the Ayah of the Day
            if self.waitElapsedSeconds == 20 {
                self.showAyahInPill = true
            } else if self.waitElapsedSeconds % 6 == 0 && !self.showAyahInPill {
                self.currentWaitDhikrIndex = (self.currentWaitDhikrIndex + 1) % self.activePhrases.count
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
        }
    }

    private func saveStats() {
        let defaults = UserDefaults.standard
        defaults.set(Self.todayDateKey(), forKey: "wd_stats_date")
        defaults.set(reclaimedSecondsToday, forKey: "wd_reclaimed_seconds")
        defaults.set(remembrancesToday, forKey: "wd_remembrances")
        defaults.set(resetsToday, forKey: "wd_resets")
    }

    private static func todayDateKey() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
}
