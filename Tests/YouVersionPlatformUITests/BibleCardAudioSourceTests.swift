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
        let catalog = try await BibleAudioSource.catalog(for: reference.versionId, session: session)
        let recordings = try await BibleAudioSource.recordings(for: reference, catalog: catalog, session: session)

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

    @Test func returnsPlayableClipBeforeRequestingLaterCatalogPages() async throws {
        let session = session()
        defer { session.invalidateAndCancel() }
        let reference = BibleReference(versionId: 222, bookId: "GEN", chapter: 1, verse: 1)

        let clip = try await BibleAudioSource.clip(for: reference, session: session)

        #expect(clip?.url == URL(string: "https://example.test/exact.mp3"))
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
        let catalog = "/v1-beta/audio-bibles"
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
                return (200, page(ids: ["missing", "combined", "invalid", "untimed"], nextPage: "\"page+2/=\""))
            }
        }
        switch components.path {
        case "\(catalog)/missing/books/GEN/chapters/1":
            return (404, "{}")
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
        default:
            return (400, "{}")
        }
    }

    private func page(ids: [String], nextPage: String, bibleID: Int = 111) -> String {
        let recordings = ids.map { id in
            """
            {"id":"\(id)","title":"Narrator","dramatized":false,"has_timings":\(id != "untimed"),
             "copyright":"Audio copyright","organization_id":null,"bible_ids":[\(bibleID)],"language_tag":"en"}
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
