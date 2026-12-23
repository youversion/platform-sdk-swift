import Foundation
import Testing
@testable import YouVersionPlatformCore
@testable import YouVersionPlatformReader
@testable import YouVersionPlatformUI

@MainActor
struct ReaderAudioViewModelTests {
    private let preferenceKey = "bible-reader-view--audio-bible-stable-id"
    private let defaults: UserDefaults

    init() throws {
        defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
    }

    /// An unresolved version must not leave a permanently disabled audio button after a previous success.
    @Test func missingVersionClearsPlayButton() async {
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        await audio.update(for: chapter(1), provider: makeProvider())
        #expect(audio.showsPlayButton)
        await audio.update(for: ReaderAudioViewModel.LoadRequest(reference: nil, verseNumbers: []), provider: makeProvider())
        #expect(!audio.showsPlayButton)
    }

    /// Simulates all four availability transitions with a delayed chapter response.
    @Test(arguments: [false, true], [false, true])
    func playButtonRetainsItsSlotUntilAvailabilityIsKnown(hadAudio: Bool, hasAudio: Bool) async throws {
        let pending = PendingChapter(recordingID: "recording")
        let provider = makeProvider(holding: pending, hasNextChapter: hasAudio)
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        #expect(!audio.showsPlayButton)
        await audio.update(for: chapter(hadAudio ? 1 : 3), provider: provider)
        await audio.update(for: ReaderAudioViewModel.LoadRequest(reference: nil, verseNumbers: [], isWaitingForVersion: true), provider: provider)
        let next = chapter(2, versionID: 222)
        let loading = Task { await audio.update(for: next, provider: provider) }
        defer {
            loading.cancel()
            pending.release()
        }

        try await pending.arrival.wait()
        #expect(audio.showsPlayButton == hadAudio)
        #expect(!audio.isAvailable(for: next.reference))
        audio.openLyrics()
        #expect(!audio.isPlaying && !audio.showsLyrics)

        pending.release()
        await loading.value
        #expect(audio.showsPlayButton == hasAudio)
        #expect(audio.isAvailable(for: next.reference) == hasAudio)
    }

    /// Scrubbing and predominantly horizontal or short gestures must leave the controls available.
    @Test func drawerIgnoresScrubberDrags() {
        let slider = CGRect(x: 20, y: 80, width: 200, height: 44)
        let down = CGSize(width: 5, height: 50)
        let thumb = CGPoint(x: 50, y: 90)
        #expect(!ReaderAudioDrawer.shouldCollapse(startLocation: thumb, translation: down, scrubberBounds: slider))
        #expect(ReaderAudioDrawer.shouldCollapse(startLocation: .zero, translation: down, scrubberBounds: slider))
        for distance in [CGSize(width: 80, height: 50), CGSize(width: 0, height: 25), CGSize(width: 0, height: -80)] {
            #expect(!ReaderAudioDrawer.shouldCollapse(startLocation: .zero, translation: distance, scrubberBounds: slider))
        }
    }

    /// Out-of-range transport callbacks cannot overflow the playback ring.
    @Test func drawerProgressClampsToClip() async throws {
        let playback = TestPlayback()
        let audio = ReaderAudioViewModel(playback: playback, userDefaults: defaults)
        defer { audio.close() }
        await audio.update(for: chapter(1), provider: makeProvider())
        audio.openDrawer()
        let clip = try #require(audio.recording?.clip)
        let owner = try #require(playback.activeOwnerID)
        playback.seek(clip: clip, ownerID: owner, to: clip.startSeconds - 1)
        #expect(audio.progress == 0)
        playback.seek(clip: clip, ownerID: owner, to: clip.endSeconds + 1)
        #expect(audio.progress == 1)
    }

    /// The reader button cannot interfere with Lyrics or a pending chapter change.
    @Test func drawerRespectsOtherPresentationsAndTransitions() async throws {
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        defer { audio.close() }
        await audio.update(for: chapter(1), provider: makeProvider())
        audio.openLyrics()
        audio.toggleDrawer()
        audio.openDrawer()
        #expect(audio.showsLyrics && !audio.showsDrawer)
        audio.close()
        audio.prepareChapterChange(to: try #require(chapter(2).reference))
        audio.openDrawer()
        #expect(!audio.showsDrawer && !audio.isAvailable(for: chapter(1).reference))
    }

    /// Reopening the drawer preserves progress and respects the playback state.
    @Test(arguments: [false, true])
    func drawerRestoresPositionWithoutChangingPlayback(paused: Bool) async throws {
        let playback = TestPlayback()
        let audio = ReaderAudioViewModel(playback: playback, userDefaults: defaults)
        defer { audio.close() }
        audio.openDrawer()
        #expect(!audio.showsDrawer)
        await audio.update(for: chapter(1), provider: makeProvider())
        audio.openDrawer()
        try #require(audio.showsDrawer && !audio.showsLyrics && audio.isPlaying)
        let clip = try #require(audio.recording?.clip)
        audio.seek(to: clip.startSeconds + clip.duration / 2)
        if paused {
            audio.togglePlayback()
        }
        audio.toggleDrawer()
        #expect(!audio.showsDrawer && audio.isPlaying == !paused)
        #expect(audio.progress == 0.5)
        audio.openDrawer()
        #expect(audio.showsDrawer && audio.isPlaying == !paused)
        #expect(audio.progress == 0.5)
        #expect(playback.playedClips.count == 1)
    }

    @Test func lyricsScrollProgressHoldsAtBothEnds() {
        let times = 10.0...30.0
        #expect(ReaderLyricsScrollTiming.fraction(at: 10, during: times) == 0)
        #expect(ReaderLyricsScrollTiming.fraction(at: 11, during: times) == 0)
        #expect(ReaderLyricsScrollTiming.fraction(at: 20, during: times) == 0.5)
        #expect(ReaderLyricsScrollTiming.fraction(at: 29, during: times) == 1)
        #expect(ReaderLyricsScrollTiming.fraction(at: 30, during: times) == 1)
        #expect(ReaderLyricsScrollTiming.fraction(at: 0.5, during: 0...1) == 0.5)
    }

    @Test func untimedChapterCanPlayWithoutAnIndexedVerseList() async throws {
        let provider = makeProvider(hasTimings: false)
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        let reference = BibleReference(versionId: 111, bookId: "GEN", chapter: 1)
        let request = ReaderAudioViewModel.LoadRequest(reference: reference, verseNumbers: [])

        await audio.update(for: request, provider: provider)

        let passage = try #require(audio.recording)
        #expect(audio.isAvailable(for: reference))
        #expect(audio.displayedVerse == nil)
        #expect(audio.adjacentVerse(isNext: true) == nil)
        #expect(passage.clip.endSeconds == 6)
    }

    @Test(arguments: [false, true])
    func returningFromLyricsKeepsPlaybackOnlyWithReaderControls(keepsPlaying: Bool) async throws {
        let provider = makeProvider()
        let playback = TestPlayback()
        let audio = ReaderAudioViewModel(playback: playback, userDefaults: defaults)
        defer { audio.close() }

        await audio.update(for: chapter(1), provider: provider)
        try #require(audio.recording != nil)
        audio.openLyrics()
        try #require(audio.isPlaying && audio.showsLyrics && audio.showsDrawer)
        #expect(!audio.readerChrome.showsDrawer && !audio.readerChrome.hasOpenedAudio)

        audio.dismissLyrics(keepsPlaying: keepsPlaying)

        #expect(!audio.showsLyrics && !audio.showsDrawer)
        #expect(audio.hasOpenedAudio == keepsPlaying)
        #expect(audio.isPlaying == keepsPlaying)
        #expect((playback.activeOwnerID != nil) == keepsPlaying)

        if keepsPlaying {
            audio.toggleDrawer()
            audio.openLyrics()
            audio.toggleDrawer()
            #expect(audio.showsLyrics && !audio.showsDrawer)
            #expect(audio.readerChrome.showsDrawer && audio.readerChrome.hasOpenedAudio)
        }
    }

    @Test(arguments: [false, true])
    func changingChapterPreservesPlayIntent(wasPlaying: Bool) async throws {
        let provider = makeProvider()
        let playback = TestPlayback()
        let audio = ReaderAudioViewModel(playback: playback, userDefaults: defaults)
        defer { audio.close() }

        await audio.update(for: chapter(1), provider: provider)
        let firstClip = try #require(audio.recording?.clip)
        audio.openLyrics()
        if !wasPlaying {
            audio.togglePlayback()
        }
        try #require(audio.isPlaying == wasPlaying)

        let next = chapter(2)
        audio.prepareChapterChange(to: try #require(next.reference))
        await audio.update(for: next, provider: provider)

        #expect(audio.loadedReference == next.reference)
        let nextClip = try #require(audio.recording?.clip)
        #expect(playback.playedClips == (wasPlaying ? [firstClip, nextClip] : [firstClip]))
        #expect(audio.isPlaying == wasPlaying)
        #expect(audio.showsLyrics && audio.showsDrawer)
    }

    @Test func collapsedLyricsCanResumeAndReopenAtThePausedVerse() async throws {
        let provider = makeProvider()
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        defer { audio.close() }

        await audio.update(for: chapter(1), provider: provider)
        try #require(audio.recording != nil)
        audio.openLyrics()
        audio.seek(to: 1.5)
        audio.toggleDrawer()
        #expect(audio.showsLyrics && !audio.showsDrawer && audio.isPlaying)

        audio.togglePlayback()
        #expect(!audio.isPlaying)
        #expect(audio.position == 1.5)
        audio.toggleDrawer()
        #expect(audio.showsLyrics && audio.showsDrawer && !audio.isPlaying)
        #expect(audio.position == 1.5)

        audio.togglePlayback()
        #expect(audio.isPlaying)
        #expect(audio.position == 1.5)
    }

    @Test func advancingToAChapterWithoutEligibleAudioClosesLyricsAndStopsPlayback() async throws {
        let provider = makeProvider()
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        defer { audio.close() }

        await audio.update(for: chapter(2), provider: provider)
        try #require(audio.recording != nil)
        audio.openLyrics()
        audio.toggleDrawer()

        let next = chapter(3)
        audio.prepareChapterChange(to: try #require(next.reference), shouldPlay: true)
        await audio.update(for: next, provider: provider)

        #expect(audio.loadedReference == next.reference)
        #expect(audio.recording == nil)
        #expect(!audio.showsLyrics && !audio.showsDrawer && !audio.isPlaying)
    }

    @Test(arguments: [false, true])
    func narratorSwitchUsesDisplayedVerseInPreambleAndFallsBackToClipStart(wasPlaying: Bool) async throws {
        let provider = makeProvider()
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        defer { audio.close() }

        await audio.update(for: chapter(1), provider: provider)
        #expect(audio.recording?.id == "recording")
        audio.openLyrics()
        if !wasPlaying {
            audio.togglePlayback()
        }
        let verse = try #require(audio.displayedVerse)
        #expect(audio.position == 0)

        audio.selectRecording(id: "alternate")
        #expect(audio.recording?.id == "alternate")
        #expect(audio.displayedVerse?.textReferences == verse.textReferences)
        #expect(audio.position == 0.75)
        #expect(audio.isPlaying == wasPlaying)

        audio.selectRecording(id: "untimed")
        #expect(audio.recording?.id == "untimed")
        #expect(audio.displayedVerse == nil)
        #expect(audio.position == 0)
        #expect(audio.isPlaying == wasPlaying)
    }

    @Test func selectionReceivesServerOrderAndKeepsOnlyPlayableRecordingsInHostOrder() async throws {
        let provider = makeProvider()
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        let reference = BibleReference(versionId: 111, bookId: "GEN", chapter: 1, verse: 1)
        let request = ReaderAudioViewModel.LoadRequest(reference: reference, verseNumbers: [1])

        await audio.update(for: request, selection: { selectedReference, catalog in
            #expect(selectedReference == reference)
            #expect(catalog.map(\.id) == ["recording", "alternate", "untimed"])
            return catalog.reversed() + catalog.filter { $0.id == "alternate" }
        }, provider: provider)

        #expect(audio.recordings.map(\.id) == ["alternate", "recording"])
        #expect(audio.recording?.id == "alternate")
        audio.selectRecording(id: "recording")
        #expect(audio.recording?.id == "recording")
        audio.selectRecording(id: "untimed")
        #expect(audio.recording?.id == "recording")
    }

    @Test func selectionKeepsTheCurrentNarratorUntilItIsExcluded() async {
        let provider = makeProvider()
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)

        await audio.update(for: chapter(1), selection: { _, catalog in
            catalog.reversed().filter { $0.id != "untimed" }
        }, provider: provider)
        #expect(audio.recordings.map(\.id) == ["alternate", "recording"])
        #expect(audio.recording?.id == "alternate")

        await audio.update(for: chapter(2), selection: { _, catalog in
            catalog.filter { $0.id != "untimed" }
        }, provider: provider)
        #expect(audio.recordings.map(\.id) == ["recording", "alternate"])
        #expect(audio.recording?.id == "alternate")

        await audio.update(for: chapter(1), selection: { _, catalog in
            catalog.filter { $0.id == "recording" }
        }, provider: provider)
        #expect(audio.recordings.map(\.id) == ["recording"])
        #expect(audio.recording?.id == "recording")
        audio.selectRecording(id: "alternate")
        #expect(audio.recording?.id == "recording")
    }

    @Test func emptySelectionMakesChapterAudioUnavailableAndClosesLyrics() async throws {
        let provider = makeProvider()
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        defer { audio.close() }

        await audio.update(for: chapter(1), provider: provider)
        try #require(audio.recording != nil)
        audio.openLyrics()
        let next = chapter(2)
        audio.prepareChapterChange(to: try #require(next.reference))

        await audio.update(for: next, selection: { _, _ in [] }, provider: provider)

        #expect(!audio.isAvailable(for: next.reference))
        #expect(audio.recordings.isEmpty)
        #expect(audio.recording == nil)
        #expect(!audio.showsLyrics && !audio.showsDrawer && !audio.isPlaying)
    }

    @Test func explicitChoiceRestoresByStableIDAndKeepsAlternatives() async {
        let provider = makeProvider()
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        await audio.update(for: chapter(1), provider: provider)
        audio.selectRecording(id: "missing")
        #expect(defaults.string(forKey: preferenceKey) == nil)
        audio.selectRecording(id: "recording")
        #expect(defaults.string(forKey: preferenceKey) == "saved-recording")
        audio.selectRecording(id: "alternate")
        #expect(defaults.string(forKey: preferenceKey) == "saved-alternate")

        let freshProvider = makeProvider(alternateID: "fresh-route")
        let restored = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        await restored.update(for: chapter(1), provider: freshProvider)
        #expect(restored.recording?.id == "fresh-route")
        #expect(restored.recording?.clip.url.lastPathComponent == "fresh-route.mp3")
        #expect(restored.recordings.count == 3)
        await restored.update(for: chapter(2, versionID: 222), provider: provider)
        #expect(restored.recording?.id == "recording")
        #expect(defaults.string(forKey: preferenceKey) == "saved-alternate")
        await restored.update(for: chapter(1), provider: provider)
        #expect(restored.recording?.id == "alternate")
    }

    @Test func selectingARecordingWithoutAStableIDDoesNotSaveItsRouteID() async {
        let provider = makeProvider()
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        await audio.update(for: chapter(1, versionID: 222), provider: provider)
        audio.selectRecording(id: "alternate")
        #expect(defaults.string(forKey: preferenceKey) == nil)
        #expect(audio.recording?.id == "alternate")
    }

    @Test func savedNarratorReturnsAfterAnUnplayablePassage() async {
        let provider = makeProvider()
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)
        let verse = BibleReference(versionId: 111, bookId: "GEN", chapter: 1, verse: 1)
        let request = ReaderAudioViewModel.LoadRequest(reference: verse, verseNumbers: [1])
        defaults.set("saved-untimed", forKey: preferenceKey)
        await audio.update(for: request, provider: provider)
        #expect(audio.recording?.id == "recording")
        #expect(defaults.string(forKey: preferenceKey) == "saved-untimed")
        await audio.update(for: chapter(1), provider: provider)
        #expect(audio.recording?.id == "untimed")
    }

    @Test func preferredRecordingIDDoesNotCarryOverToAnotherCatalog() async throws {
        let provider = makeProvider()
        let audio = ReaderAudioViewModel(playback: TestPlayback(), userDefaults: defaults)

        await audio.update(for: chapter(1), provider: provider)
        audio.selectRecording(id: "alternate")
        try #require(audio.recording?.id == "alternate")

        await audio.update(for: chapter(1, versionID: 222), provider: provider)

        #expect(audio.recordings.map(\.id) == ["recording", "alternate", "untimed"])
        #expect(audio.recording?.id == "recording")
    }

    @Test func sleepTimerPreventsPlaybackFromRestartingAfterAChapterLoad() async throws {
        let pending = PendingChapter(recordingID: "recording")
        let provider = makeProvider(holding: pending)
        let (deadline, expiry) = AsyncStream<Void>.makeStream()
        let timer = ReaderAudioSleepTimer { _ in
            var sleeper = deadline.makeAsyncIterator()
            _ = await sleeper.next()
        }
        let playback = TestPlayback()
        let audio = ReaderAudioViewModel(playback: playback, sleepTimer: timer, userDefaults: defaults)
        defer {
            audio.close()
            expiry.finish()
            pending.release()
        }

        await audio.update(for: chapter(1), provider: provider)
        try #require(audio.recording != nil)
        audio.openLyrics()
        try #require(audio.isPlaying)
        audio.setSleepTimer(.seconds(10))
        let expiryTask = try #require(timer.expiryTask)
        let next = chapter(2)
        audio.prepareChapterChange(to: try #require(next.reference))
        #expect(audio.isChangingChapter)
        let loading = Task { await audio.update(for: next, provider: provider) }
        defer { loading.cancel() }
        try await pending.arrival.wait()
        #expect(audio.isChangingChapter)
        #expect(audio.loadedReference == nil)
        #expect(audio.sleepTimerDuration != nil)
        expiry.finish()
        await expiryTask.value
        #expect(audio.sleepTimerDuration == nil)
        pending.release()
        await loading.value

        #expect(!audio.isChangingChapter)
        #expect(playback.playedClips.count == 1)
        #expect(audio.loadedReference == next.reference)
        #expect(audio.recording != nil)
        #expect(!audio.isPlaying)
        #expect(audio.showsLyrics && audio.showsDrawer)
    }

    @Test(arguments: [false, true])
    func chapterBecomesPlayableBeforeOtherNarratorsFinishLoading(usesAlternateNarrator: Bool) async throws {
        let selectedID = usesAlternateNarrator ? "alternate" : "recording"
        let delayedID = usesAlternateNarrator ? "recording" : "alternate"
        let pending = PendingChapter(recordingID: delayedID)
        let provider = makeProvider(holding: pending)
        let playback = TestPlayback()
        let audio = ReaderAudioViewModel(playback: playback, userDefaults: defaults)
        defer {
            audio.close()
            pending.release()
        }

        await audio.update(for: chapter(1), provider: provider)
        audio.selectRecording(id: selectedID)
        try #require(audio.recording?.id == selectedID)
        audio.openLyrics()
        try #require(audio.isPlaying)
        let started = AudioSignal()
        playback.onPlay = { started.send() }
        let next = chapter(2)
        audio.prepareChapterChange(to: try #require(next.reference), shouldPlay: true)
        let loading = Task { await audio.update(for: next, provider: provider) }
        defer { loading.cancel() }
        try await pending.arrival.wait()
        try await started.wait()
        let playingClip = try #require(audio.recording?.clip)
        #expect(playback.playedClips.last == playingClip)
        #expect(audio.isAvailable(for: next.reference))
        #expect(audio.isPlaying)
        #expect(!audio.isChangingChapter)
        #expect(audio.recording?.id == selectedID)
        #expect(audio.recordings.map(\.id) == [selectedID])

        pending.release()
        await loading.value
        #expect(audio.recordings.map(\.id) == ["recording", "alternate", "untimed"])
        #expect(audio.recording?.id == selectedID)
        #expect(audio.recording?.clip == playingClip)
        #expect(audio.isPlaying)
        #expect(playback.playedClips.count == 2)
    }

    private func chapter(_ number: Int, versionID: Int = 111) -> ReaderAudioViewModel.LoadRequest {
        ReaderAudioViewModel.LoadRequest(
            reference: BibleReference(versionId: versionID, bookId: "GEN", chapter: number),
            verseNumbers: [1]
        )
    }

    private func makeProvider(
        hasTimings: Bool = true, alternateID: String = "alternate",
        holding pending: PendingChapter? = nil, hasNextChapter: Bool = true
    ) -> BibleAudioSource.Provider {
        BibleAudioSource.Provider(
            loadCatalog: { versionID in
                let entries = ["recording", alternateID, "untimed"].map { id in
                    let stableID = id == alternateID ? "saved-alternate" : "saved-\(id)"
                    return YouVersionAudioBible(
                        id: id, stableID: versionID == 222 ? nil : stableID, title: id, isDramatized: false,
                        hasTimings: id == alternateID || (id == "recording" && hasTimings),
                        copyright: nil, organizationID: nil, bibleIDs: [versionID], languageTag: "en"
                    )
                }
                return BibleAudioSource.Catalog(versionID: versionID, recordings: entries)
            },
            loadRecording: { reference, entry in
                guard [1, 2].contains(reference.chapter) else {
                    return nil
                }
                if let pending, reference.chapter == 2 && entry.id == pending.recordingID {
                    await pending.hold()
                }
                if reference.chapter == 2 && !hasNextChapter {
                    return nil
                }
                let cue = BibleAudioClip.Cue(
                    passageID: reference.chapterPassageId + ".1",
                    startSeconds: entry.id == alternateID ? 0.75 : 0.25, endSeconds: 3
                )
                return BibleAudioRecording(
                    id: entry.id, title: entry.title, copyright: nil, isDramatized: false,
                    url: URL(fileURLWithPath: "/\(reference.chapterPassageId)/\(entry.id).mp3"),
                    cues: entry.hasTimings ? [cue] : [], untimedChapterDuration: entry.hasTimings ? nil : 6
                )
            }
        )
    }
}

@MainActor
private final class TestPlayback: ReaderAudioPlaying {
    private(set) var activeOwnerID: UUID?
    let completedOwnerID: UUID? = nil
    private(set) var isPlaybackRequested = false
    private(set) var position: TimeInterval?
    private(set) var playedClips: [BibleAudioClip] = []
    var onPlay: (() -> Void)?

    func play(clip: BibleAudioClip, ownerID: UUID, at position: TimeInterval?, rate: Float) {
        activeOwnerID = ownerID
        isPlaybackRequested = true
        self.position = position ?? self.position ?? clip.startSeconds
        playedClips.append(clip)
        onPlay?()
    }

    func pause(ownerID: UUID) {
        if activeOwnerID == ownerID {
            isPlaybackRequested = false
        }
    }

    func stop(ownerID: UUID) {
        if activeOwnerID == ownerID {
            activeOwnerID = nil
            isPlaybackRequested = false
            position = nil
        }
    }

    func seek(clip: BibleAudioClip, ownerID: UUID, to position: TimeInterval) {
        if activeOwnerID == ownerID {
            self.position = position
        }
    }

    func setRate(_ rate: Float, ownerID: UUID) {}
}

/// A one-shot signal that also works when the event precedes the wait.
private final class AudioSignal: Sendable {
    private let event = AsyncStream<Void>.makeStream()

    func send() {
        event.continuation.yield()
        event.continuation.finish()
    }

    func wait(sourceLocation: SourceLocation = #_sourceLocation) async throws {
        let timeout = Task {
            try await Task.sleep(for: .seconds(10))
            event.continuation.finish()
        }
        defer { timeout.cancel() }
        var iterator = event.stream.makeAsyncIterator()
        try #require(await iterator.next() != nil, "No audio signal within 10 seconds", sourceLocation: sourceLocation)
    }
}

private final class PendingChapter: Sendable {
    let recordingID: String
    let arrival = AudioSignal()
    private let releaseSignal = AsyncStream<Void>.makeStream()

    init(recordingID: String) {
        self.recordingID = recordingID
    }

    func hold() async {
        arrival.send()
        var release = releaseSignal.stream.makeAsyncIterator()
        _ = await release.next()
    }

    func release() {
        releaseSignal.continuation.finish()
    }
}
