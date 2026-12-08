import Foundation
import Observation

/// A wall-clock timer that follows the Reader audio session across presentation and chapter changes.
@MainActor
@Observable
final class ReaderAudioSleepTimer {
    private(set) var duration: Duration?
    @ObservationIgnored private var expiryTask: Task<Void, Never>?

    /// Replaces any earlier timer with a new one started at selection time.
    func schedule(for duration: Duration, onExpire: @escaping @MainActor () -> Void) {
        cancel()
        self.duration = duration
        let deadline = ContinuousClock.now.advanced(by: duration)
        expiryTask = Task { [weak self] in
            do {
                try await ContinuousClock().sleep(until: deadline)
                try Task.checkCancellation()
                guard let self else {
                    return
                }
                self.duration = nil
                expiryTask = nil
                onExpire()
            } catch {}
        }
    }

    /// Turns off the timer and discards its expiry callback.
    func cancel() {
        expiryTask?.cancel()
        expiryTask = nil
        duration = nil
    }
}
