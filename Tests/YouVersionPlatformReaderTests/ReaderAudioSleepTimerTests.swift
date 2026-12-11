import Testing
@testable import YouVersionPlatformReader

@MainActor
struct ReaderAudioSleepTimerTests {
    @Test func replacingTimerOnlyFiresTheLatestCallback() async throws {
        let (sleepRequests, requests) = AsyncStream<CheckedContinuation<Void, Never>>.makeStream()
        let timer = ReaderAudioSleepTimer { _ in
            await withCheckedContinuation { requests.yield($0) }
        }
        var sleepers = sleepRequests.makeAsyncIterator()
        var callbacks: [Duration] = []
        let originalDuration = Duration.seconds(10)
        let replacementDuration = Duration.seconds(20)

        timer.schedule(for: originalDuration) { callbacks.append(originalDuration) }
        let originalTask = try #require(timer.expiryTask)
        let originalSleep = try #require(await sleepers.next())
        timer.schedule(for: replacementDuration) { callbacks.append(replacementDuration) }
        let replacementTask = try #require(timer.expiryTask)
        let replacementSleep = try #require(await sleepers.next())
        #expect(timer.duration == replacementDuration)

        originalSleep.resume()
        await originalTask.value
        #expect(callbacks.isEmpty)
        #expect(timer.duration == replacementDuration)

        replacementSleep.resume()
        await replacementTask.value
        #expect(callbacks == [replacementDuration])
        #expect(timer.duration == nil)
        #expect(timer.expiryTask == nil)
    }

    @Test func turningOffTimerCancelsItsCallback() async throws {
        let (deadline, expiry) = AsyncStream<Void>.makeStream()
        let timer = ReaderAudioSleepTimer { _ in
            var sleeper = deadline.makeAsyncIterator()
            _ = await sleeper.next()
        }
        var fired = false
        timer.schedule(for: .seconds(10)) { fired = true }
        let task = try #require(timer.expiryTask)

        timer.cancel()
        expiry.finish()
        await task.value

        #expect(!fired)
        #expect(timer.duration == nil)
        #expect(timer.expiryTask == nil)
    }
}
