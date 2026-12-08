import Foundation

final class ResetScheduler {
    private var timer: Timer?

    func start() {
        stop()
        timer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    private var minutesElapsed = 0

    private func tick() {
        let state = AppState.shared
        guard state.eyeResetAutoEnabled, !state.isShowingEyeReset else { return }
        minutesElapsed += 1
        if minutesElapsed >= max(state.eyeResetIntervalMinutes, 5) {
            minutesElapsed = 0
            state.startEyeBreathReset(duration: 20)
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}
