import AVFoundation
import Foundation
import Testing
@testable import YouVersionPlatformUI

@MainActor
struct BibleAudioPlaybackTests {
    @Test func takeoverAndScopeExitCancelPriorPlaybackRequests() {
        let viewModel = BibleAudioPlayback()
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
                ownerID: cardID,
                scopeID: scopeID,
                onStarted: { starts += 1 },
                onStopped: { stops += 1 }
            )
        }

        play(cardID: firstCard, scopeID: firstScope)
        #expect(viewModel.activeOwnerID == firstCard)
        #expect(viewModel.isPlaybackRequested)

        play(cardID: secondCard, scopeID: secondScope)
        viewModel.stop(scopeID: firstScope)
        viewModel.stop(ownerID: firstCard)
        #expect(viewModel.activeOwnerID == secondCard)
        #expect(viewModel.isPlaybackRequested)

        viewModel.stop(scopeID: secondScope)
        #expect(viewModel.activeOwnerID == nil)
        #expect(!viewModel.isPlaybackRequested)
        #expect(starts == 0)
        #expect(stops == 0)
    }

#if os(macOS)
    @Test func playbackCallbacksFollowStartPauseResumeAndClipCompletion() async throws {
        enum Event {
            case started
            case stopped
            case resumed
            case stoppedAfterResume
        }

        let url = try silentAudioFile()
        defer { try? FileManager.default.removeItem(at: url) }

        let viewModel = BibleAudioPlayback()
        let cardID = UUID()
        defer { viewModel.stop(ownerID: cardID) }
        let clip = BibleAudioClip(url: url, startSeconds: 0.4, endSeconds: 2.0)
        var events: [Event] = []

        func toggle(start: Event = .started, stop: Event = .stopped) {
            viewModel.toggle(
                clip: clip,
                ownerID: cardID,
                scopeID: cardID,
                onStarted: { events.append(start) },
                onStopped: { events.append(stop) }
            )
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

        toggle(start: .resumed, stop: .stoppedAfterResume)
        try await waitUntil { events.count >= 3 && (viewModel.playbackProgress ?? 0) > beforePause }
        try await waitUntil { events.count >= 4 }
        #expect(events == [.started, .stopped, .resumed, .stoppedAfterResume])
        #expect(viewModel.activeOwnerID == nil)
        #expect(viewModel.playbackProgress == nil)
    }

    @Test(arguments: [4.0, 8.01])
    func readerSeekClampsAndKeepsTheCurrentPlayIntent(endSeconds: TimeInterval) async throws {
        let url = try silentAudioFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let viewModel = BibleAudioPlayback()
        let owner = UUID()
        let clip = BibleAudioClip(url: url, startSeconds: 1, endSeconds: endSeconds)
        defer { viewModel.stop(ownerID: owner) }

        viewModel.play(clip: clip, ownerID: owner, at: 2, rate: 1)
        try await waitUntil { (viewModel.position ?? 0) > 2.05 }
        viewModel.pause(ownerID: owner)
        viewModel.seek(clip: clip, ownerID: owner, to: -10)
        #expect(viewModel.position == 1)
        #expect(!viewModel.isPlaybackRequested)

        viewModel.play(clip: clip, ownerID: owner, at: nil, rate: 1.5)
        try await waitUntil { (viewModel.position ?? 0) > 1.05 }
        viewModel.seek(clip: clip, ownerID: owner, to: 50)
        try await waitUntil { !viewModel.isPlaybackRequested }
        #expect(viewModel.activeOwnerID == owner)
        #expect(viewModel.position == endSeconds)
        #expect(viewModel.completedOwnerID == nil)

        viewModel.play(clip: clip, ownerID: owner, at: clip.startSeconds, rate: 1.5)
        try await waitUntil { (viewModel.position ?? 0) > 1.05 }
        #expect(viewModel.isPlaybackRequested)
        #expect((viewModel.position ?? 0) < 2)
    }

    @Test func readerReportsNaturalCompletionAndClearsItWhenPlaybackRestarts() async throws {
        let url = try silentAudioFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let viewModel = BibleAudioPlayback()
        let owner = UUID()
        let clip = BibleAudioClip(url: url, startSeconds: 0, endSeconds: 1)
        defer { viewModel.stop(ownerID: owner) }

        viewModel.play(clip: clip, ownerID: owner, at: 0.1, rate: 1)
        try await waitUntil { viewModel.completedOwnerID == owner }
        #expect(!viewModel.isPlaybackRequested)
        #expect(viewModel.position == 1)

        viewModel.play(clip: clip, ownerID: owner, at: 0, rate: 1)
        #expect(viewModel.completedOwnerID == nil)
        #expect(viewModel.isPlaybackRequested)
    }

    @Test(arguments: [8.01, 8.021])
    func clipEndJustPastAssetDurationStillPlays(endSeconds: TimeInterval) async throws {
        let url = try silentAudioFile()
        defer { try? FileManager.default.removeItem(at: url) }
        let playback = BibleAudioPlayback()
        let cardID = UUID()
        defer { playback.stop(ownerID: cardID) }
        let clip = BibleAudioClip(url: url, startSeconds: 7.5, endSeconds: endSeconds)
        var didStart = false
        var didStop = false

        playback.toggle(
            clip: clip, ownerID: cardID, scopeID: cardID,
            onStarted: { didStart = true }, onStopped: { didStop = true }
        )

        try await waitUntil { didStart && didStop }
        #expect(playback.activeOwnerID == nil)
    }

    private func silentAudioFile() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".caf")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 8_000, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 64_000))
        buffer.frameLength = buffer.frameCapacity
        buffer.floatChannelData?[0].initialize(repeating: 0, count: Int(buffer.frameLength))
        try AVAudioFile(forWriting: url, settings: format.settings).write(from: buffer)
        return url
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(4))
        while !condition() && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(condition())
    }
#endif
}
