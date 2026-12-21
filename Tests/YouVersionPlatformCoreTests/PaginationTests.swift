import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import YouVersionPlatformCore

@MainActor
struct PaginationTests {
    /// A continuation token advances past an empty page, while an empty token ends the list.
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

    /// A 204 response represents an empty language list.
    @Test func languagesAcceptNoContent() async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        HTTPMocking.setHandler(token: token) { request in
            (Data(), HTTPURLResponse(url: request.url!, statusCode: 204, httpVersion: nil, headerFields: nil)!)
        }
        let languages = try await YouVersionAPI.Languages.languages(session: session)
        #expect(languages.isEmpty)
    }

    /// A literal plus must survive URL encoding and decoding in all three page-token builders.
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
