import Foundation
import Testing
import YouVersionPlatformCore
@testable import YouVersionPlatformReader
@testable import YouVersionPlatformUI

@MainActor
struct ReaderAudioViewModelTests {
    private let preferenceKey = "bible-reader-view--audio-bible-stable-id"
    private let defaults: UserDefaults

    init() throws {
        defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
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
        let session = session(hasTimings: false)
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)
        let reference = BibleReference(versionId: 111, bookId: "GEN", chapter: 1)
        let request = ReaderAudioViewModel.LoadRequest(reference: reference, verseNumbers: [])

        await audio.update(for: request, session: session)

        let passage = try #require(audio.recording)
        #expect(audio.isAvailable(for: reference))
        #expect(audio.displayedVerse == nil)
        #expect(audio.adjacentVerse(isNext: true) == nil)
        #expect(passage.clip.endSeconds == 6)
    }

    @Test(arguments: [false, true])
    func returningFromLyricsKeepsPlaybackOnlyWithReaderControls(keepsPlaying: Bool) async throws {
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let playback = makePlayback()
        let audio = ReaderAudioViewModel(playback: playback, userDefaults: defaults)
        defer { audio.close() }

        await audio.update(for: chapter(1), session: session)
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
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)
        defer { audio.close() }

        await audio.update(for: chapter(1), session: session)
        try #require(audio.recording != nil)
        audio.openLyrics()
        if !wasPlaying {
            audio.togglePlayback()
        }
        try #require(audio.isPlaying == wasPlaying)

        let next = chapter(2)
        audio.prepareChapterChange(to: try #require(next.reference))
        await audio.update(for: next, session: session)

        #expect(audio.loadedReference == next.reference)
        #expect(audio.recording != nil)
        #expect(audio.isPlaying == wasPlaying)
        #expect(audio.showsLyrics && audio.showsDrawer)
    }

    @Test func collapsedLyricsCanResumeAndReopenAtThePausedVerse() async throws {
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)
        defer { audio.close() }

        await audio.update(for: chapter(1), session: session)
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
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)
        defer { audio.close() }

        await audio.update(for: chapter(2), session: session)
        try #require(audio.recording != nil)
        audio.openLyrics()
        audio.toggleDrawer()

        let next = chapter(3)
        audio.prepareChapterChange(to: try #require(next.reference), shouldPlay: true)
        await audio.update(for: next, session: session)

        #expect(audio.loadedReference == next.reference)
        #expect(audio.recording == nil)
        #expect(!audio.showsLyrics && !audio.showsDrawer && !audio.isPlaying)
    }

    @Test(arguments: [false, true])
    func narratorSwitchUsesDisplayedVerseInPreambleAndFallsBackToClipStart(wasPlaying: Bool) async throws {
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)
        defer { audio.close() }

        await audio.update(for: chapter(1), session: session)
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
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)
        let reference = BibleReference(versionId: 111, bookId: "GEN", chapter: 1, verse: 1)
        let request = ReaderAudioViewModel.LoadRequest(reference: reference, verseNumbers: [1])

        await audio.update(for: request, selection: { selectedReference, catalog in
            #expect(selectedReference == reference)
            #expect(catalog.map(\.id) == ["recording", "alternate", "untimed"])
            return catalog.reversed() + catalog.filter { $0.id == "alternate" }
        }, session: session)

        #expect(audio.recordings.map(\.id) == ["alternate", "recording"])
        #expect(audio.recording?.id == "alternate")
        audio.selectRecording(id: "recording")
        #expect(audio.recording?.id == "recording")
        audio.selectRecording(id: "untimed")
        #expect(audio.recording?.id == "recording")
    }

    @Test func selectionKeepsTheCurrentNarratorUntilItIsExcluded() async {
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)

        await audio.update(for: chapter(1), selection: { _, catalog in
            catalog.reversed().filter { $0.id != "untimed" }
        }, session: session)
        #expect(audio.recordings.map(\.id) == ["alternate", "recording"])
        #expect(audio.recording?.id == "alternate")

        await audio.update(for: chapter(2), selection: { _, catalog in
            catalog.filter { $0.id != "untimed" }
        }, session: session)
        #expect(audio.recordings.map(\.id) == ["recording", "alternate"])
        #expect(audio.recording?.id == "alternate")

        await audio.update(for: chapter(1), selection: { _, catalog in
            catalog.filter { $0.id == "recording" }
        }, session: session)
        #expect(audio.recordings.map(\.id) == ["recording"])
        #expect(audio.recording?.id == "recording")
        audio.selectRecording(id: "alternate")
        #expect(audio.recording?.id == "recording")
    }

    @Test func emptySelectionMakesChapterAudioUnavailableAndClosesLyrics() async throws {
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)
        defer { audio.close() }

        await audio.update(for: chapter(1), session: session)
        try #require(audio.recording != nil)
        audio.openLyrics()
        let next = chapter(2)
        audio.prepareChapterChange(to: try #require(next.reference))

        await audio.update(for: next, selection: { _, _ in [] }, session: session)

        #expect(!audio.isAvailable(for: next.reference))
        #expect(audio.recordings.isEmpty)
        #expect(audio.recording == nil)
        #expect(!audio.showsLyrics && !audio.showsDrawer && !audio.isPlaying)
    }

    @Test func explicitChoiceRestoresByStableIDAndKeepsAlternatives() async {
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)
        await audio.update(for: chapter(1), session: session)
        audio.selectRecording(id: "missing")
        #expect(defaults.string(forKey: preferenceKey) == nil)
        audio.selectRecording(id: "recording")
        #expect(defaults.string(forKey: preferenceKey) == "saved-recording")
        audio.selectRecording(id: "alternate")
        #expect(defaults.string(forKey: preferenceKey) == "saved-alternate")

        let freshSession = self.session(alternateID: "fresh-route")
        defer { freshSession.finishTasksAndInvalidate() }
        let restored = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)
        await restored.update(for: chapter(1), session: freshSession)
        #expect(restored.recording?.id == "fresh-route")
        #expect(restored.recording?.clip.url.lastPathComponent == "fresh-route.mp3")
        #expect(restored.recordings.count == 3)
        await restored.update(for: chapter(2, versionID: 222), session: session)
        #expect(restored.recording?.id == "recording")
        #expect(defaults.string(forKey: preferenceKey) == "saved-alternate")
        await restored.update(for: chapter(1), session: session)
        #expect(restored.recording?.id == "alternate")
    }

    @Test func selectingARecordingWithoutAStableIDDoesNotSaveItsRouteID() async {
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)
        await audio.update(for: chapter(1, versionID: 222), session: session)
        audio.selectRecording(id: "alternate")
        #expect(defaults.string(forKey: preferenceKey) == nil)
        #expect(audio.recording?.id == "alternate")
    }

    @Test func savedNarratorReturnsAfterAnUnplayablePassage() async {
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)
        let verse = BibleReference(versionId: 111, bookId: "GEN", chapter: 1, verse: 1)
        let request = ReaderAudioViewModel.LoadRequest(reference: verse, verseNumbers: [1])
        defaults.set("saved-untimed", forKey: preferenceKey)
        await audio.update(for: request, session: session)
        #expect(audio.recording?.id == "recording")
        #expect(defaults.string(forKey: preferenceKey) == "saved-untimed")
        await audio.update(for: chapter(1), session: session)
        #expect(audio.recording?.id == "untimed")
    }

    @Test func preferredRecordingIDDoesNotCarryOverToAnotherCatalog() async throws {
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: makePlayback(), userDefaults: defaults)

        await audio.update(for: chapter(1), session: session)
        audio.selectRecording(id: "alternate")
        try #require(audio.recording?.id == "alternate")

        await audio.update(for: chapter(1, versionID: 222), session: session)

        #expect(audio.recordings.map(\.id) == ["recording", "alternate", "untimed"])
        #expect(audio.recording?.id == "recording")
    }

    @Test func sleepTimerPreventsPlaybackFromRestartingAfterAChapterLoad() async throws {
        try await withAudioTimeout {
            try await verifySleepTimerDuringChapterLoad()
        }
    }

    private func verifySleepTimerDuringChapterLoad() async throws {
        let pendingChapter = PendingChapter()
        let requestID = UUID().uuidString
        await ReaderAudioURLProtocol.pendingChapters.register(pendingChapter, for: requestID)
        let session = session(holdingChapterFor: requestID)
        let (deadline, expiry) = AsyncStream<Void>.makeStream()
        let timer = ReaderAudioSleepTimer { _ in
            var sleeper = deadline.makeAsyncIterator()
            _ = await sleeper.next()
        }
        let audio = ReaderAudioViewModel(playback: makePlayback(), sleepTimer: timer, userDefaults: defaults)
        defer {
            audio.close()
            expiry.finish()
            session.finishTasksAndInvalidate()
            Task { await ReaderAudioURLProtocol.pendingChapters.release(for: requestID) }
        }

        await audio.update(for: chapter(1), session: session)
        try #require(audio.recording != nil)
        audio.openLyrics()
        try #require(audio.isPlaying)
        audio.setSleepTimer(.seconds(10))
        let expiryTask = try #require(timer.expiryTask)
        let next = chapter(2)
        audio.prepareChapterChange(to: try #require(next.reference))
        #expect(audio.isChangingChapter)
        let loading = try await pendingChapter.startLoading {
            await audio.update(for: next, session: session)
        }
        #expect(audio.isChangingChapter)
        #expect(audio.loadedReference == nil)
        #expect(audio.sleepTimerDuration != nil)
        expiry.finish()
        await expiryTask.value
        #expect(audio.sleepTimerDuration == nil)
        await ReaderAudioURLProtocol.pendingChapters.release(for: requestID)
        await loading.value

        #expect(!audio.isChangingChapter)
        #expect(audio.loadedReference == next.reference)
        #expect(audio.recording != nil)
        #expect(!audio.isPlaying)
        #expect(audio.showsLyrics && audio.showsDrawer)
    }

    @Test(arguments: [false, true])
    func chapterBecomesPlayableBeforeOtherNarratorsFinishLoading(usesAlternateNarrator: Bool) async throws {
        try await withAudioTimeout {
            try await verifyEarlyPlayback(usesAlternateNarrator: usesAlternateNarrator)
        }
    }

    private func verifyEarlyPlayback(usesAlternateNarrator: Bool) async throws {
        let pendingChapter = PendingChapter()
        let requestID = UUID().uuidString
        let selectedID = usesAlternateNarrator ? "alternate" : "recording"
        let delayedID = usesAlternateNarrator ? "recording" : "alternate"
        await ReaderAudioURLProtocol.pendingChapters.register(pendingChapter, for: requestID)
        let session = session(holdingChapterFor: requestID, holdingRecording: delayedID)
        let (preparations, signal) = AsyncStream<Void>.makeStream()
        let audio = ReaderAudioViewModel(playback: makePlayback { signal.yield() }, userDefaults: defaults)
        defer {
            audio.close()
            session.finishTasksAndInvalidate()
            Task { await ReaderAudioURLProtocol.pendingChapters.release(for: requestID) }
        }

        await audio.update(for: chapter(1), session: session)
        audio.selectRecording(id: selectedID)
        try #require(audio.recording?.id == selectedID)
        var playback = preparations.makeAsyncIterator()
        audio.openLyrics()
        try #require(await playback.next() != nil)
        let next = chapter(2)
        audio.prepareChapterChange(to: try #require(next.reference), shouldPlay: true)
        let loading = try await pendingChapter.startLoading {
            await audio.update(for: next, session: session)
        }
        try #require(await playback.next() != nil)
        #expect(audio.isAvailable(for: next.reference))
        #expect(audio.isPlaying)
        #expect(!audio.isChangingChapter)
        #expect(audio.recording?.id == selectedID)
        #expect(audio.recordings.map(\.id) == [selectedID])

        await ReaderAudioURLProtocol.pendingChapters.release(for: requestID)
        await loading.value
        #expect(audio.recordings.map(\.id) == ["recording", "alternate", "untimed"])
        #expect(audio.recording?.id == selectedID)
    }

    /// Swift Testing's timeLimit trait only accepts whole minutes.
    private func withAudioTimeout(_ operation: @escaping @MainActor @Sendable () async throws -> Void) async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            defer { group.cancelAll() }
            group.addTask { try await operation() }
            group.addTask {
                try await Task.sleep(for: .seconds(10))
                Issue.record("Reader audio test timed out after 10 seconds")
            }
            try await group.next()
        }
    }

    /// Keep the transport preparing until stopped so AVFoundation never fetches the fixture URLs.
    private func makePlayback(onPreparing: @escaping () -> Void = {}) -> BibleAudioPlayback {
        BibleAudioPlayback { _ in
            onPreparing()
            var cancellation = AsyncStream<Void> { _ in }.makeAsyncIterator()
            _ = await cancellation.next()
            throw CancellationError()
        }
    }

    private func chapter(_ number: Int, versionID: Int = 111) -> ReaderAudioViewModel.LoadRequest {
        ReaderAudioViewModel.LoadRequest(
            reference: BibleReference(versionId: versionID, bookId: "GEN", chapter: number),
            verseNumbers: [1]
        )
    }

    private func session(
        holdingChapterFor requestID: String? = nil, holdingRecording: String = "recording",
        hasTimings: Bool = true, alternateID: String = "alternate"
    ) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ReaderAudioURLProtocol.self]
        var headers = [ReaderAudioURLProtocol.alternateIDHeader: alternateID]
        if let requestID {
            headers[ReaderAudioURLProtocol.holdHeader] = requestID
            headers[ReaderAudioURLProtocol.heldRecordingHeader] = holdingRecording
        }
        if !hasTimings {
            headers[ReaderAudioURLProtocol.untimedHeader] = "true"
        }
        configuration.httpAdditionalHeaders = headers
        return URLSession(configuration: configuration)
    }
}

private final class ReaderAudioURLProtocol: URLProtocol, @unchecked Sendable {
    static let holdHeader = "X-Hold-Next-Chapter"
    static let heldRecordingHeader = "X-Held-Recording"
    static let alternateIDHeader = "X-Alternate-Recording-ID"
    static let untimedHeader = "X-Untimed-Recording"
    static let pendingChapters = PendingChapters()

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let alternateID = request.value(forHTTPHeaderField: Self.alternateIDHeader) ?? "alternate"
        let hasTimings = request.value(forHTTPHeaderField: Self.untimedHeader) != "true"
        if url.path == "/v1/audio-bibles" {
            let versionID = url.query()?.contains("bible_id=222") == true ? 222 : 111
            let recordings = [
                catalogEntry(id: "recording", versionID: versionID, hasTimings: hasTimings),
                catalogEntry(id: alternateID, versionID: versionID, hasTimings: true, stableID: "saved-alternate"),
                catalogEntry(id: "untimed", versionID: versionID, hasTimings: false)
            ]
            respond(url: url, json: """
                {"data":[\(recordings.joined(separator: ","))],"total_size":\(recordings.count)}
                """)
            return
        }
        let chapter = url.lastPathComponent
        let recording = url.pathComponents.dropFirst(3).first
        guard let recording, ["recording", alternateID, "untimed"].contains(recording),
              url.path == "/v1/audio-bibles/\(recording)/books/GEN/chapters/\(chapter)" else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        guard ["1", "2"].contains(chapter) else {
            respond(url: url, json: "", status: 404)
            return
        }
        let start = recording == alternateID ? 750 : 250
        let includesTimings = recording == alternateID || (recording == "recording" && hasTimings)
        let timings = includesTimings ? """
            [{"passage_id":"GEN.\(chapter).1","start_ms":\(start),"end_ms":3000}]
            """ : "null"
        let json = """
            {"id":"\(chapter)","passage_id":"GEN.\(chapter)","duration_ms":6000,
            "playback_sources":[{"url":"https://example.test/\(recording).mp3","format":"mp3"}],
            "timings":\(timings)}
            """
        if chapter == "2" && recording == request.value(forHTTPHeaderField: Self.heldRecordingHeader),
           let requestID = request.value(forHTTPHeaderField: Self.holdHeader) {
            Task { @Sendable [self] in
                await Self.pendingChapters.hold(for: requestID)
                respond(url: url, json: json)
            }
        } else {
            respond(url: url, json: json)
        }
    }

    override func stopLoading() {}

    private func catalogEntry(id: String, versionID: Int, hasTimings: Bool, stableID: String? = nil) -> String {
        let stableID = versionID == 222 ? "null" : "\"\(stableID ?? "saved-\(id)")\""
        return """
        {"id":"\(id)","stable_id":\(stableID),"title":"\(id)","dramatized":false,"has_timings":\(hasTimings),
        "copyright":null,"organization_id":null,"bible_ids":[\(versionID)],"language_tag":"en"}
        """
    }

    private func respond(url: URL, json: String, status: Int = 200) {
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

/// Routes each blocked chapter response to its own test.
private actor PendingChapters {
    private var chapters: [String: PendingChapter] = [:]

    func register(_ chapter: PendingChapter, for requestID: String) {
        chapters[requestID] = chapter
    }

    func hold(for requestID: String) async {
        await chapters[requestID]?.hold()
    }

    func release(for requestID: String) {
        chapters.removeValue(forKey: requestID)?.release()
    }
}

/// Holds a second chapter response until the test releases it.
private final class PendingChapter: Sendable {
    private let arrival = AsyncStream<Void>.makeStream()
    private let releaseSignal = AsyncStream<Void>.makeStream()

    /// Return the running update once the mock has withheld its response.
    @MainActor
    func startLoading(_ update: @escaping @MainActor () async -> Void) async throws -> Task<Void, Never> {
        let loading = Task {
            defer { arrival.continuation.finish() }
            await update()
        }
        var arrivals = arrival.stream.makeAsyncIterator()
        try #require(await arrivals.next() != nil, "Chapter load finished without the expected held request")
        return loading
    }

    /// Suspend the response until the test releases it.
    func hold() async {
        arrival.continuation.yield()
        var release = releaseSignal.stream.makeAsyncIterator()
        _ = await release.next()
    }

    /// Unblock the response even if the test failed before the request arrived.
    func release() {
        releaseSignal.continuation.finish()
    }
}
