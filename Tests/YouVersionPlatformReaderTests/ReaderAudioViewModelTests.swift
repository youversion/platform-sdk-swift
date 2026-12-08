import Foundation
import Testing
import YouVersionPlatformCore
@testable import YouVersionPlatformReader
@testable import YouVersionPlatformUI

@MainActor
struct ReaderAudioViewModelTests {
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
        let audio = ReaderAudioViewModel(playback: BibleAudioPlayback())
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
        let playback = BibleAudioPlayback()
        let audio = ReaderAudioViewModel(playback: playback)
        defer { audio.close() }

        await audio.update(for: chapter(1), session: session)
        try #require(audio.recording != nil)
        audio.openLyrics()
        try #require(audio.isPlaying && audio.showsLyrics && audio.showsDrawer)

        audio.dismissLyrics(keepsPlaying: keepsPlaying)

        #expect(!audio.showsLyrics && !audio.showsDrawer)
        #expect(audio.hasOpenedAudio == keepsPlaying)
        #expect(audio.isPlaying == keepsPlaying)
        #expect((playback.activeOwnerID != nil) == keepsPlaying)
    }

    @Test(arguments: [false, true])
    func changingChapterPreservesPlayIntent(wasPlaying: Bool) async throws {
        let session = session()
        defer { session.finishTasksAndInvalidate() }
        let audio = ReaderAudioViewModel(playback: BibleAudioPlayback())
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

    @Test func sleepTimerPreventsPlaybackFromRestartingAfterAChapterLoad() async throws {
        let session = session(holdsNextChapter: true)
        let audio = ReaderAudioViewModel(playback: BibleAudioPlayback())
        defer {
            audio.close()
            session.finishTasksAndInvalidate()
        }

        await audio.update(for: chapter(1), session: session)
        try #require(audio.recording != nil)
        audio.openLyrics()
        try #require(audio.isPlaying)
        audio.setSleepTimer(.seconds(1))
        let next = chapter(2)
        audio.prepareChapterChange(to: try #require(next.reference))
        let loading = Task { await audio.update(for: next, session: session) }
        let pendingChapter = ReaderAudioURLProtocol.pendingChapter
        defer { Task { await pendingChapter.release() } }

        try await waitUntil { await pendingChapter.isLoading }
        #expect(audio.loadedReference == nil)
        #expect(audio.sleepTimerDuration != nil)
        try await waitUntil { audio.sleepTimerDuration == nil }
        await pendingChapter.release()
        await loading.value

        #expect(audio.loadedReference == next.reference)
        #expect(audio.recording != nil)
        #expect(!audio.isPlaying)
        #expect(audio.showsLyrics && audio.showsDrawer)
    }

    private func chapter(_ number: Int) -> ReaderAudioViewModel.LoadRequest {
        ReaderAudioViewModel.LoadRequest(reference: BibleReference(versionId: 111, bookId: "GEN", chapter: number), verseNumbers: [1])
    }

    private func session(holdsNextChapter: Bool = false, hasTimings: Bool = true) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ReaderAudioURLProtocol.self]
        var headers: [String: String] = [:]
        if holdsNextChapter {
            headers[ReaderAudioURLProtocol.holdHeader] = "true"
        }
        if !hasTimings {
            headers[ReaderAudioURLProtocol.untimedHeader] = "true"
        }
        configuration.httpAdditionalHeaders = headers
        return URLSession(configuration: configuration)
    }

    private func waitUntil(_ condition: () async -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while !(await condition()) {
            try #require(ContinuousClock.now < deadline)
            try await Task.sleep(for: .milliseconds(5))
        }
    }
}

private final class ReaderAudioURLProtocol: URLProtocol, @unchecked Sendable {
    static let holdHeader = "X-Hold-Next-Chapter"
    static let untimedHeader = "X-Untimed-Recording"
    static let pendingChapter = PendingChapter()

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let hasTimings = request.value(forHTTPHeaderField: Self.untimedHeader) != "true"
        if url.path == "/v1-beta/audio-bibles" {
            respond(url: url, json: """
                {"data":[{"id":"recording","title":"Narrator","dramatized":false,"has_timings":\(hasTimings),
                "copyright":null,"organization_id":null,"bible_ids":[111],"language_tag":"en"}],"total_size":1}
                """)
            return
        }
        let chapter = url.lastPathComponent
        guard url.path == "/v1-beta/audio-bibles/recording/books/GEN/chapters/\(chapter)" && ["1", "2"].contains(chapter) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let timings = hasTimings ? """
            [{"passage_id":"GEN.\(chapter).1","start_ms":250,"end_ms":3000}]
            """ : "null"
        let json = """
            {"id":"\(chapter)","passage_id":"GEN.\(chapter)","duration_ms":6000,
            "playback_sources":[{"url":"https://example.test/audio.mp3","format":"mp3"}],
            "timings":\(timings)}
            """
        if chapter == "2" && request.value(forHTTPHeaderField: Self.holdHeader) == "true" {
            Task { @Sendable [self] in
                await Self.pendingChapter.hold()
                respond(url: url, json: json)
            }
        } else {
            respond(url: url, json: json)
        }
    }

    override func stopLoading() {}

    private func respond(url: URL, json: String) {
        guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

/// Holds just the timer test's second chapter response until the countdown expires.
private actor PendingChapter {
    private(set) var isLoading = false
    private var isReleased = false
    private var continuation: CheckedContinuation<Void, Never>?

    /// Suspends the mock response until the test releases it.
    func hold() async {
        isLoading = true
        if !isReleased {
            await withCheckedContinuation { continuation = $0 }
        }
    }

    /// Resumes the response, including when the wait failed before the request arrived.
    func release() {
        isReleased = true
        continuation?.resume()
        continuation = nil
    }
}
