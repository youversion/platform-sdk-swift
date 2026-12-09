import Testing
@testable import YouVersionPlatformReader

@MainActor
struct ReaderAudioSleepTimerTests {
    @Test func replacingTimerOnlyFiresTheLatestCallback() async {
        let timer = ReaderAudioSleepTimer()
        let (callbacks, continuation) = AsyncStream<Duration>.makeStream()
        defer {
            timer.cancel()
            continuation.finish()
        }

        let originalDuration = Duration.milliseconds(10)
        let replacementDuration = Duration.milliseconds(20)
        timer.schedule(for: originalDuration) { continuation.yield(originalDuration) }
        timer.schedule(for: replacementDuration) { continuation.yield(replacementDuration) }
        #expect(timer.duration == replacementDuration)

        let firedDuration = await withTaskGroup(of: Duration?.self) { group in
            group.addTask {
                var callback = callbacks.makeAsyncIterator()
                return await callback.next()
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(1))
                return nil
            }
            defer { group.cancelAll() }
            return await group.next() ?? nil
        }
        #expect(firedDuration == replacementDuration, "Expected the replacement callback within one second")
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
