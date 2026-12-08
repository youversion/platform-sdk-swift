import Testing
@testable import YouVersionPlatformReader

@MainActor
struct ReaderAudioSleepTimerTests {
    @Test func replacingTimerOnlyFiresTheLatestCallback() async throws {
        let timer = ReaderAudioSleepTimer()
        var cancelledTimerFired = false
        timer.schedule(for: .milliseconds(10)) { cancelledTimerFired = true }

        await confirmation { didExpire in
            timer.schedule(for: .milliseconds(20)) { didExpire() }
            #expect(timer.duration == .milliseconds(20))
            let deadline = ContinuousClock.now.advanced(by: .seconds(2))
            while timer.duration != nil && ContinuousClock.now < deadline {
                await Task.yield()
            }
        }
        #expect(!cancelledTimerFired)
        #expect(timer.duration == nil)
    }

    @Test func turningOffTimerCancelsItsCallback() async throws {
        let timer = ReaderAudioSleepTimer()
        await confirmation(expectedCount: 0) { didExpire in
            timer.schedule(for: .milliseconds(10)) { didExpire() }
            timer.cancel()
            try? await Task.sleep(for: .milliseconds(50))
        }
        #expect(timer.duration == nil)
    }
}
