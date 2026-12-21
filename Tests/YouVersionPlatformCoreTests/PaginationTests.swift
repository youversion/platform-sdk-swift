import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import YouVersionPlatformCore

@MainActor
struct PaginationTests {
    @Test func highlightsFollowOpaqueTokensAcrossEmptyPages() async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let pages = [
            #"{"data":[{"bible_id":1,"passage_id":"GEN.1.1","color":"ffffff"}],"next_page_token":"a+b/c=="}"#,
            #"{"data":[],"next_page_token":"last"}"#,
            #"{"data":[{"bible_id":1,"passage_id":"GEN.1.3","color":"ffffff"}],"next_page_token":""}"#
        ]
        var requests: [URLRequest] = []
        HTTPMocking.setHandler(token: token) { request in
            let index = requests.count
            requests.append(request)
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (Data((pages.indices.contains(index) ? pages[index] : "{}").utf8), response)
        }

        let highlights = try await YouVersionAPI.Highlights.highlights(
            bibleId: 1, passageId: "GEN.1", accessToken: "test", session: session
        )
        #expect(highlights.map(\.passageId) == ["GEN.1.1", "GEN.1.3"])
        #expect(requests.count == 3)
        let tokens = requests.map { request -> String? in
            #expect(request.cachePolicy == .reloadIgnoringLocalCacheData)
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test")
            let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            #expect(items.contains(URLQueryItem(name: "bible_id", value: "1")))
            #expect(items.contains(URLQueryItem(name: "passage_id", value: "GEN.1")))
            return items.first { $0.name == "page_token" }?.value
        }
        #expect(tokens == [nil, "a+b/c==", "last"])
        #expect(requests.contains { $0.url?.query?.contains("a%2Bb") == true })
    }

    @Test(arguments: [204, 503])
    func laterHighlightPagePreservesSnapshotSemantics(status: Int) async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let page = #"{"data":[{"bible_id":1,"passage_id":"GEN.1.1","color":"ffffff"}],"next_page_token":"next"}"#
        var count = 0
        HTTPMocking.setHandler(token: token) { request in
            count += 1
            let response = HTTPURLResponse(url: request.url!, statusCode: count == 1 ? 200 : status, httpVersion: nil, headerFields: nil)!
            return (Data(page.utf8), response)
        }
        let snapshot = try await YouVersionAPI.Highlights.chapterHighlights(
            bibleId: 1, passageId: "GEN.1", accessToken: "test", session: session
        )
        #expect(count == 2)
        #expect(snapshot?.count == (status == 204 ? 1 : nil))
    }

    @Test func versionsFollowEmptyPagesUntilTokenIsEmpty() async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let pages = [
            #"{"data":[],"next_page_token":"next"}"#,
            #"{"data":[{"id":1,"title":"Version One","language_tag":"en"}],"next_page_token":""}"#
        ]
        var count = 0
        HTTPMocking.setHandler(token: token) { request in
            let page = try #require(pages.indices.contains(count) ? pages[count] : nil)
            count += 1
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (Data(page.utf8), response)
        }
        let versions = try await YouVersionAPI.Bible.versions(session: session)
        #expect(versions.map(\.id) == [1])
        #expect(count == 2)
    }

    @Test func languagesAcceptNoContent() async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        HTTPMocking.setHandler(token: token) { request in
            (Data(), HTTPURLResponse(url: request.url!, statusCode: 204, httpVersion: nil, headerFields: nil)!)
        }
        let languages = try await YouVersionAPI.Languages.languages(session: session)
        #expect(languages.isEmpty)
    }

    @Test func opaqueTokensEncodeLiteralPlus() throws {
        let token = "a+b/c=="
        let urls = [
            URLBuilder.versionsURL(pageToken: token),
            URLBuilder.languagesURL(country: nil, pageToken: token),
            URLBuilder.searchVersesURL(query: "love", bibleID: 1, userIntent: .text, pageSize: 10, pageToken: token)
        ]
        for url in urls {
            let components = try #require(url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) })
            #expect(components.percentEncodedQuery?.contains("page_token=a%2Bb") == true)
            #expect(components.queryItems?.contains(URLQueryItem(name: "page_token", value: token)) == true)
        }
    }
}
