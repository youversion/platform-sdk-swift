import Foundation
import Testing
import YouVersionPlatformCore
@testable import YouVersionPlatformUI

struct BibleCardAudioSourceTests {
    @Test func skipsRecordingsWithoutAPlayableExactClip() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ChapterAudioProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }

        let reference = BibleReference(versionId: 111, bookId: "GEN", chapter: 1, verse: 1)
        let clip = try await BibleCardAudioSource.clip(for: reference, session: session)

        #expect(clip?.url == URL(string: "https://example.test/exact.mp3"))
        #expect(clip?.startSeconds == 0)
        #expect(clip?.endSeconds == 3)
    }
}

private final class ChapterAudioProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url,
              url.absoluteString == "https://www.bible.com/api/bible/audio?usfm=GEN.1&versionId=111",
              !request.httpShouldHandleCookies,
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        let json = """
            {
              "versionId": 111,
              "chapterUsfm": "GEN.1",
              "recordings": [
                {
                  "mp3Url": "https://example.test/combined.mp3",
                  "isDefault": true,
                  "verseTimings": [{"usfm": "GEN.1.1-2", "startSeconds": 0, "endSeconds": 5}]
                },
                {
                  "mp3Url": "file:///not-a-stream.mp3",
                  "verseTimings": [{"usfm": "GEN.1.1", "startSeconds": 0, "endSeconds": 3}]
                },
                {
                  "mp3Url": 8
                },
                {
                  "mp3Url": "https://example.test/untimed.mp3",
                  "verseTimings": null
                },
                {
                  "mp3Url": "https://example.test/exact.mp3",
                  "verseTimings": [{"usfm": "GEN.1.1", "startSeconds": 0, "endSeconds": 3}]
                }
              ]
            }
            """
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
