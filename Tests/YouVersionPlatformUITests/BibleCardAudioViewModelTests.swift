import AVFoundation
import Foundation
import Testing
@testable import YouVersionPlatformUI

@MainActor
struct BibleCardAudioViewModelTests {
    @Test func takeoverAndScopeExitCancelPriorPlaybackRequests() {
        let viewModel = BibleCardAudioViewModel()
        let clip = BibleAudioClip(url: URL(filePath: "/test.mp3"), startSeconds: 0, endSeconds: 1)
        let firstCard = UUID()
        let secondCard = UUID()
        let firstScope = UUID()
        let secondScope = UUID()
        var starts = 0
        var stops = 0

        func play(cardID: UUID, scopeID: UUID) {
            viewModel.toggle(
                clip: clip,
                cardID: cardID,
                scopeID: scopeID,
                onStarted: { starts += 1 },
                onStopped: { stops += 1 }
            )
        }

        play(cardID: firstCard, scopeID: firstScope)
        #expect(viewModel.activeCardID == firstCard)
        #expect(viewModel.isPlaybackRequested)

        play(cardID: secondCard, scopeID: secondScope)
        viewModel.stop(scopeID: firstScope)
        viewModel.stop(cardID: firstCard)
        #expect(viewModel.activeCardID == secondCard)
        #expect(viewModel.isPlaybackRequested)

        viewModel.stop(scopeID: secondScope)
        #expect(viewModel.activeCardID == nil)
        #expect(!viewModel.isPlaybackRequested)
        #expect(starts == 0)
        #expect(stops == 0)
    }

#if os(macOS)
    @Test func playbackCallbacksFollowStartPauseResumeAndClipCompletion() async throws {
        enum Event {
            case started
            case stopped
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".caf")
        defer { try? FileManager.default.removeItem(at: url) }
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 8_000, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 64_000))
        buffer.frameLength = buffer.frameCapacity
        buffer.floatChannelData?[0].initialize(repeating: 0, count: Int(buffer.frameLength))
        try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)

        let viewModel = BibleCardAudioViewModel()
        let cardID = UUID()
        defer { viewModel.stop(cardID: cardID) }
        let clip = BibleAudioClip(url: url, startSeconds: 0.4, endSeconds: 2.0)
        var events: [Event] = []

        func toggle() {
            viewModel.toggle(
                clip: clip,
                cardID: cardID,
                scopeID: cardID,
                onStarted: { events.append(.started) },
                onStopped: { events.append(.stopped) }
            )
        }

        func waitUntil(_ condition: () -> Bool) async throws {
            let deadline = ContinuousClock.now.advanced(by: .seconds(4))
            while !condition() && ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(10))
            }
            try #require(condition())
        }

        #expect(viewModel.playbackProgress == nil)
        toggle()
        try await waitUntil { events.first == .started && (viewModel.playbackProgress ?? 0) > 0.05 }
        let beforePause = try #require(viewModel.playbackProgress)
        #expect(beforePause < 0.5)

        toggle()
        #expect(events == [.started, .stopped])
        try await Task.sleep(for: .milliseconds(150))
        #expect(viewModel.playbackProgress == beforePause)

        toggle()
        try await waitUntil { events.count >= 3 && (viewModel.playbackProgress ?? 0) > beforePause }
        try await waitUntil { events.count >= 4 }
        #expect(events == [.started, .stopped, .started, .stopped])
        #expect(viewModel.activeCardID == nil)
        #expect(viewModel.playbackProgress == nil)
    }
#endif
}
