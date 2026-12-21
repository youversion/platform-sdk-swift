import Foundation
import Testing
import YouVersionPlatformCore
@testable import YouVersionPlatformUI

struct BibleCardAudioSourceTests {
    @Test func skipsMissingAndInexactChaptersAcrossCatalogPages() async throws {
        let session = session()
        defer { session.invalidateAndCancel() }

        let reference = BibleReference(versionId: 111, bookId: "GEN", chapter: 1, verse: 1)
        let clip = try await BibleAudioSource.clip(for: reference, session: session)

        #expect(clip?.url == URL(string: "https://example.test/exact.mp3"))
        #expect(clip?.startSeconds == 0)
        #expect(clip?.endSeconds == 3.25)
    }

    @Test func readerPreservesCatalogOrderAndRecordingCopyright() async throws {
        let session = session()
        defer { session.invalidateAndCancel() }

        let reference = BibleReference(versionId: 111, bookId: "GEN", chapter: 1)
        let provider = BibleAudioSource.Provider.live(session: session)
        let catalog = try await provider.loadCatalog(reference.versionId)
        let recordings = try await BibleAudioSource.recordings(for: reference, catalog: catalog, provider: provider)

        #expect(recordings.map(\.id) == ["combined", "untimed", "exact"])
        #expect(recordings.last?.copyright == "Audio copyright")
        let untimed = try #require(recordings.first { $0.id == "untimed" })
        let passage = try #require(untimed.passage(for: reference, verseNumbers: [1, 2]))
        #expect(passage.clip.startSeconds == 0)
        #expect(passage.clip.endSeconds == 6)
        #expect(passage.verses.isEmpty)
        let verse = BibleReference(versionId: 111, bookId: "GEN", chapter: 1, verse: 1)
        #expect(untimed.passage(for: verse, verseNumbers: [1]) == nil)
    }

    @Test(arguments: [(2, 410.277), (3, nil)] as [(Int, TimeInterval?)])
    func chapterTimingAllowsOnlySmallEndOverruns(chapterNumber: Int, expectedEnd: TimeInterval?) async throws {
        let session = session()
        defer { session.invalidateAndCancel() }
        let reference = BibleReference(versionId: 111, bookId: "GEN", chapter: chapterNumber)

        let provider = BibleAudioSource.Provider.live(session: session)
        let catalog = try await provider.loadCatalog(reference.versionId)
        let recordings = try await BibleAudioSource.recordings(for: reference, catalog: catalog, provider: provider)
        let passage = try #require(recordings.first).passage(for: reference, verseNumbers: [1, 2])

        #expect(passage?.clip.endSeconds == expectedEnd)
        #expect(passage?.verses.last?.endSeconds == expectedEnd)
    }

    @Test func returnsPlayableClipBeforeRequestingLaterCatalogPages() async throws {
        let session = session()
        defer { session.invalidateAndCancel() }
        let reference = BibleReference(versionId: 222, bookId: "GEN", chapter: 1, verse: 1)

        let clip = try await BibleAudioSource.clip(for: reference, session: session)

        #expect(clip?.url == URL(string: "https://example.test/exact.mp3"))
    }

    @MainActor
    @Test func selectionCanPreferARecordingFromALaterPage() async throws {
        let session = session()
        defer { session.invalidateAndCancel() }
        let reference = BibleReference(versionId: 333, bookId: "GEN", chapter: 1, verse: 1)
        var catalogs: [[String]] = []

        let clip = try await BibleAudioSource.clip(for: reference, selection: { passage, recordings in
            #expect(passage == reference)
            catalogs.append(recordings.map(\.id))
            return Array(recordings.reversed())
        }, session: session)

        #expect(catalogs == [["first", "untimed", "preferred"]])
        #expect(clip?.url == URL(string: "https://example.test/preferred.mp3"))
    }

    @Test(arguments: [true, false])
    func selectionCanExcludeTheDefaultRecording(keepsUntimedRecording: Bool) async throws {
        let session = session()
        defer { session.invalidateAndCancel() }
        let reference = BibleReference(versionId: 333, bookId: "GEN", chapter: 1, verse: 1)

        let clip = try await BibleAudioSource.clip(
            for: reference, selection: { _, recordings in
                recordings.filter { keepsUntimedRecording && !$0.hasTimings }
            }, session: session
        )

        #expect(clip == nil)
    }

    @Test(arguments: ["combined", "unavailable"])
    func selectionFallsBackWithinReturnedRecordings(firstRecordingID: String) async throws {
        let session = session()
        defer { session.invalidateAndCancel() }
        let reference = BibleReference(versionId: 111, bookId: "GEN", chapter: 1, verse: 1)

        let clip = try await BibleAudioSource.clip(for: reference, selection: { _, recordings in
            recordings.filter { $0.id == firstRecordingID || $0.id == "exact" }
        }, session: session)

        #expect(clip?.url == URL(string: "https://example.test/exact.mp3"))
    }

    @Test func selectionCannotUseARecordingFromAnotherListing() async throws {
        let session = session()
        defer { session.invalidateAndCancel() }
        let otherRecordings = try await YouVersionAPI.AudioBibles.recordings(bibleID: 222, session: session).data
        let reference = BibleReference(versionId: 333, bookId: "GEN", chapter: 1, verse: 1)

        let clip = try await BibleAudioSource.clip(for: reference, selection: { _, _ in otherRecordings }, session: session)

        #expect(clip == nil)
    }

    private func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ChapterAudioProtocol.self]
        return URLSession(configuration: configuration)
    }
}

private final class ChapterAudioProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        if let url = request.url, let components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            let (status, json) = payload(for: components)
            if let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil) {
                client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: Data(json.utf8))
                client?.urlProtocolDidFinishLoading(self)
            } else {
                client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            }
        } else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
        }
    }

    override func stopLoading() {}

    private func payload(for components: URLComponents) -> (Int, String) {
        let catalog = "/v1/audio-bibles"
        if components.path == catalog && components.queryItems?.contains(URLQueryItem(name: "bible_id", value: "222")) == true {
            if components.queryItems?.contains(where: { $0.name == "page_token" }) == true {
                return (500, "{}")
            }
            return (200, page(ids: ["exact"], nextPage: "\"later\"", bibleID: 222))
        }
        if components.path == catalog && components.queryItems?.contains(URLQueryItem(name: "bible_id", value: "111")) == true {
            if components.queryItems?.contains(URLQueryItem(name: "page_token", value: "page+2/=")) == true {
                return (200, page(ids: ["exact"], nextPage: "null"))
            }
            if components.queryItems?.contains(where: { $0.name == "page_token" }) != true {
                return (200, page(ids: ["missing", "combined", "invalid", "untimed", "unavailable"], nextPage: "\"page+2/=\""))
            }
        }
        if components.path == catalog && components.queryItems?.contains(URLQueryItem(name: "bible_id", value: "333")) == true {
            if components.queryItems?.contains(URLQueryItem(name: "page_token", value: "selection-next")) == true {
                return (200, page(ids: ["preferred"], nextPage: "null", bibleID: 333))
            }
            return (200, page(ids: ["first", "untimed", "different-version"], nextPage: "\"selection-next\"", bibleID: 333))
        }
        switch components.path {
        case "\(catalog)/missing/books/GEN/chapters/1":
            return (404, "{}")
        case "\(catalog)/unavailable/books/GEN/chapters/1":
            return (500, "{}")
        case "\(catalog)/combined/books/GEN/chapters/1":
            return (200, chapter(url: "https://example.test/combined.mp3", cue: "GEN.1.1-2", end: 5000))
        case "\(catalog)/invalid/books/GEN/chapters/1":
            return (200, chapter(url: "file:///invalid.mp3", cue: "GEN.1.1", end: 3250))
        case "\(catalog)/untimed/books/GEN/chapters/1":
            return (200, """
                {"id":"1","passage_id":"GEN.1","duration_ms":6000,
                 "playback_sources":[{"url":"https://example.test/untimed.mp3","format":"mp3"}],"timings":null}
                """)
        case "\(catalog)/exact/books/GEN/chapters/1":
            return (200, chapter(url: "https://example.test/exact.mp3", cue: "GEN.1.1", end: 3250))
        case "\(catalog)/exact/books/GEN/chapters/2", "\(catalog)/exact/books/GEN/chapters/3":
            let number = components.path.hasSuffix("/2") ? 2 : 3
            let end = number == 2 ? 410320 : 410777
            return (200, """
                {"id":"\(number)","passage_id":"GEN.\(number)","duration_ms":410277,
                 "playback_sources":[{"url":"https://example.test/exact.mp3","format":"mp3"}],
                 "timings":[{"passage_id":"GEN.\(number).1","start_ms":200,"end_ms":397900},
                            {"passage_id":"GEN.\(number).2","start_ms":397900,"end_ms":\(end)}]}
                """)
        case "\(catalog)/first/books/GEN/chapters/1":
            return (200, chapter(url: "https://example.test/first.mp3", cue: "GEN.1.1", end: 3000))
        case "\(catalog)/preferred/books/GEN/chapters/1":
            return (200, chapter(url: "https://example.test/preferred.mp3", cue: "GEN.1.1", end: 4100))
        default:
            return (400, "{}")
        }
    }

    private func page(ids: [String], nextPage: String, bibleID: Int = 111) -> String {
        let recordings = ids.map { id in
            """
            {"id":"\(id)","title":"Narrator","dramatized":false,"has_timings":\(id != "untimed"),
             "copyright":"Audio copyright","organization_id":null,"bible_ids":[\(id == "different-version" ? 444 : bibleID)],"language_tag":"en"}
            """
        }
        return """
            {"data":[\(recordings.joined(separator: ","))],"next_page_token":\(nextPage),"total_size":5}
            """
    }

    private func chapter(url: String, cue: String, end: Int) -> String {
        """
        {"id":"1","passage_id":"GEN.1","duration_ms":6000,
         "playback_sources":[{"format":"mp3","url":"\(url)"}],
         "timings":[{"passage_id":"\(cue)","start_ms":200,"end_ms":\(end)}]}
        """
    }
}
