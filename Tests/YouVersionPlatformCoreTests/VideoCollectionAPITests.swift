import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
import YouVersionPlatformCore

extension ConfigurationStateTests {
    @Suite(.serialized)
    struct VideoCollectionAPITests {
        /// Lists full resources without a publisher filter and preserves language and opaque pagination.
        @Test(arguments: [nil, 1, 99])
        func collectionPreservesParametersAndResolvesVideos(pageSize: Int?) async throws {
            let (session, token) = HTTPMocking.makeSession()
            defer { HTTPMocking.clear(token: token) }
            let cursor = "a+b/c==&?%"
            HTTPMocking.setHandler(token: token) { request in
                let components = try #require(URLComponents(url: request.url!, resolvingAgainstBaseURL: false))
                #expect(components.path == "/v1/videos")
                #expect(components.queryItems?.first { $0.name == "page_size" }?.value == pageSize.map(String.init))
                #expect(components.queryItems?.first { $0.name == "page_token" }?.value == cursor)
                #expect(components.queryItems?.contains { $0.name.contains("organization") } == false)
                #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer video-tests")
                #expect(request.value(forHTTPHeaderField: "Accept-Language") == nil)
                let json = """
                {"data":[{"id":"video","organization_id":"publisher","passage_ids":["GEN.1","GEN.2.1-3"],
                "thumbnail":{"url":"https://cdn.example.com/video-images/ref/image.jpg?signature=a%2Bb&size=thumb"},
                "playback_sources":[],"playback_preview_sources":[]}],"total_size":9,"next_page_token":"next"}
                """
                return (Data(json.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
            let page = try await YouVersionAPI.Videos.videos(
                pageSize: pageSize, pageToken: cursor, accessToken: "video-tests", session: session
            )
            let video = try #require(page.videos.first)
            #expect(video.organizationID == "publisher")
            #expect(video.passageIDs == ["GEN.1", "GEN.2.1-3"])
            #expect(video.thumbnail?.url?.absoluteString == "https://cdn.example.com/video-images/ref/image.jpg?signature=a%2Bb")
            #expect(page.totalSize == 9)
            #expect(page.nextPageToken == "next")
            let encoded = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(video)) as? [String: Any])
            #expect(encoded["passage_ids"] as? [String] == ["GEN.1", "GEN.2.1-3"])
            #expect(encoded["references"] == nil)
            #expect(encoded["passage_id"] == nil)
        }

        /// Continues an empty page without interpreting the total as the number of accessible videos.
        @Test func emptyPageCanContinue() async throws {
            let (session, token) = HTTPMocking.makeSession()
            defer { HTTPMocking.clear(token: token) }
            HTTPMocking.setHandler(token: token) { request in
                let components = try #require(URLComponents(url: request.url!, resolvingAgainstBaseURL: false))
                let hasCursor = components.queryItems?.contains(URLQueryItem(name: "page_token", value: "next")) == true
                let json = hasCursor
                    ? #"{"data":[{"id":"last","playback_sources":[],"playback_preview_sources":[]}],"total_size":10}"#
                    : #"{"data":[],"total_size":10,"next_page_token":"next"}"#
                return (Data(json.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
            let first = try await YouVersionAPI.Videos.videos(accessToken: "video-tests", session: session)
            #expect(first.videos.isEmpty)
            #expect(first.nextPageToken == "next")
            let second = try await YouVersionAPI.Videos.videos(pageSize: 1, pageToken: first.nextPageToken, accessToken: "video-tests", session: session)
            #expect(second.videos.map(\.id) == ["last"])
            #expect(second.nextPageToken == nil)
        }

        /// Treats no content as an empty final collection.
        @Test func noContentReturnsEmptyCollection() async throws {
            let (session, token) = HTTPMocking.makeSession()
            defer { HTTPMocking.clear(token: token) }
            HTTPMocking.setHandler(token: token) { request in
                (Data(), HTTPURLResponse(url: request.url!, statusCode: 204, httpVersion: nil, headerFields: nil)!)
            }
            let page = try await YouVersionAPI.Videos.videos(accessToken: "video-tests", session: session)
            #expect(page.videos.isEmpty)
            #expect(page.totalSize == 0)
            #expect(page.nextPageToken == nil)
        }

        /// Rejects page sizes outside the server's numeric range before networking.
        @Test(arguments: [-1, 0, 100])
        func invalidPageSizeIsRejected(pageSize: Int) async {
            await #expect(throws: YouVersionAPIRequestError.self) {
                try await YouVersionAPI.Videos.videos(pageSize: pageSize)
            }
        }

        /// Keeps HTTP failures distinct from empty collections.
        @Test(arguments: [401, 403, 400, 424, 500])
        func httpFailuresThrow(status: Int) async {
            let (session, token) = HTTPMocking.makeSession()
            defer { HTTPMocking.clear(token: token) }
            HTTPMocking.setHandler(token: token) { request in
                (Data(), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
            }
            let expected: YouVersionAPIError = [401, 403].contains(status) ? .notPermitted : .cannotDownload
            await #expect(throws: expected) {
                try await YouVersionAPI.Videos.videos(accessToken: "video-tests", session: session)
            }
        }

        /// Requires a collection envelope and rejects malformed passage lists.
        @Test(arguments: ["", "{}", #"{"data":[]}"#, #"{"data":[{"id":"video","passage_ids":"GEN.1","playback_sources":[],"playback_preview_sources":[]}],"total_size":1}"#])
        func malformedResponsesThrow(json: String) async {
            let (session, token) = HTTPMocking.makeSession()
            defer { HTTPMocking.clear(token: token) }
            HTTPMocking.setHandler(token: token) { request in
                (Data(json.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
            await #expect(throws: DecodingError.self) {
                try await YouVersionAPI.Videos.videos(accessToken: "video-tests", session: session)
            }
        }
    }
}
