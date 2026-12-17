import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
@testable import YouVersionPlatformCore

struct TagsAPITests {
    private let verse = BibleReference(versionId: 111, bookId: "JHN", chapter: 3, verse: 16)
    private let range = BibleReference(versionId: 59, bookId: "JHN", chapter: 3, verseStart: 17, verseEnd: 19)
    private let json = """
    {"label":"faith","status":"private","passages":[
      {"bible_id":111,"passage_id":"JHN.3.16"},{"bible_id":59,"passage_id":"JHN.3.17-19"}]}
    """

    @Test(arguments: ["", " ", "a+b/c=="])
    func onlyEmptyContinuationTokensBecomeNil(token: String) throws {
        let data = Data(#"{"data":[],"next_page_token":"\#(token)"}"#.utf8)
        let page = try JSONDecoder().decode(YouVersionTagCollection.self, from: data)
        #expect(page.nextPageToken == (token.isEmpty ? nil : token))
    }

    @Test
    func filteredCollectionPreservesPageTokenAndPassages() async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let data = Data("{\"data\":[\(json)],\"total_size\":1,\"next_page_token\":\"next\"}".utf8)
        HTTPMocking.setHandler(token: token) { request in
            let url = try #require(request.url)
            #expect(request.httpMethod == "GET")
            #expect(url.path == "/v1-beta/tags")
            #expect(url.query == "bible_id=59&passage_id=JHN.3.17-19&page_size=99&page_token=a%2Bb%26c")
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer token")
            #expect(request.cachePolicy == .reloadIgnoringLocalCacheData)
            return (data, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        let page = try await YouVersionAPI.Tags.tags(reference: range, pageSize: 99, pageToken: "a+b&c", accessToken: "token", session: session)
        #expect(page.totalSize == 1)
        #expect(page.nextPageToken == "next")
        let tag = try #require(page.tags.first)
        #expect(tag.id == "faith")
        #expect(tag.status == .private)
        #expect(tag.references == [verse, range])
    }

    @Test(arguments: [200, 204])
    func unfilteredPageHasNoTotal(status: Int) async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        HTTPMocking.setHandler(token: token) { request in
            #expect(request.url?.query == nil)
            let data = status == 204 ? Data() : Data(#"{"data":[],"total_size":null}"#.utf8)
            return (data, HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }
        let page = try await YouVersionAPI.Tags.tags(accessToken: "token", session: session)
        #expect(page.tags.isEmpty)
        #expect(page.totalSize == nil)
        #expect(page.nextPageToken == nil)
    }

    @Test
    func labelIsOneEncodedSegmentAndRedactedInDiagnostics() async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let label = "private label/é?#%"
        let data = Data(json.replacingOccurrences(of: "faith", with: label).utf8)
        HTTPMocking.setHandler(token: token) { request in
            let url = try #require(request.url)
            #expect(url.path(percentEncoded: true) == "/v1-beta/tags/private%20label%2F%C3%A9%3F%23%25")
            #expect(!APIRequestDiagnostics.requestSummary(request).contains("private"))
            return (data, HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        let tag = try await YouVersionAPI.Tags.tag(label: label, accessToken: "token", session: session)
        #expect(tag.label == label)
    }

    @Test(arguments: [200, 201])
    func applicationUsesFlatBody(status: Int) async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let data = Data(json.utf8)
        HTTPMocking.setHandler(token: token) { request in
            #expect(request.httpMethod == "POST")
            #expect(request.url?.path == "/v1-beta/tags")
            #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
            let body = try #require(request.bodyStreamAsJSON() as? [String: Any])
            #expect(body["label"] as? String == "faith")
            #expect(body["bible_id"] as? Int == 111)
            #expect(body["passage_id"] as? String == "JHN.3.16")
            #expect(body["status"] as? String == (status == 201 ? "private" : nil))
            return (data, HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }
        let tag = try await YouVersionAPI.Tags.applyTag(
            "faith", to: verse, status: status == 201 ? .private : nil, accessToken: "token", session: session
        )
        #expect(tag.references == [verse, range])
    }

    @Test(arguments: [0, 1, 50])
    func patchSendsIndependentDeltas(addCount: Int) async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let data = Data(json.utf8)
        HTTPMocking.setHandler(token: token) { request in
            #expect(request.httpMethod == "PATCH")
            #expect(request.url?.path == "/v1-beta/tags/faith")
            let body = try #require(request.bodyStreamAsJSON() as? [String: [[String: Any]]])
            if addCount > 0 {
                #expect(body["add_passages"]?.first?["bible_id"] as? Int == 111)
                #expect(body["add_passages"]?.first?["passage_id"] as? String == "JHN.3.16")
            }
            #expect(body["add_passages"]?.count == (addCount == 0 ? nil : addCount))
            #expect(body["remove_passages"]?.first?["passage_id"] as? String == (addCount == 50 ? nil : "JHN.3.17-19"))
            return (data, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        let tag = try await YouVersionAPI.Tags.updateTag(
            label: "faith", adding: Array(repeating: verse, count: addCount), removing: addCount == 50 ? [] : [range],
            accessToken: "token", session: session
        )
        #expect(tag.references == [verse, range])
    }

    @Test(arguments: [true, false])
    func removalPreservesRequestID(singlePassage: Bool) async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let id = UUID()
        HTTPMocking.setHandler(token: token) { request in
            #expect(request.httpMethod == "DELETE")
            #expect(request.url?.path == "/v1-beta/tags/faith")
            let filter = singlePassage ? "bible_id=111&passage_id=JHN.3.16&" : ""
            #expect(request.url?.query == filter + "request_id=" + id.uuidString)
            return (Data(), HTTPURLResponse(url: request.url!, statusCode: 204, httpVersion: nil, headerFields: nil)!)
        }
        if singlePassage {
            try await YouVersionAPI.Tags.removeTag("faith", from: verse, requestID: id, accessToken: "token", session: session)
        } else {
            try await YouVersionAPI.Tags.deleteTag(label: "faith", requestID: id, accessToken: "token", session: session)
        }
    }

    @Test
    func invalidInputsFailBeforeAuthentication() async {
        await #expect(throws: YouVersionAPIRequestError.self) { try await YouVersionAPI.Tags.tags(pageSize: 100) }
        await #expect(throws: YouVersionAPIRequestError.self) { try await YouVersionAPI.Tags.tag(label: "") }
        await #expect(throws: YouVersionAPIRequestError.self) { try await YouVersionAPI.Tags.applyTag("faith", to: verse.chapterReference) }
        await #expect(throws: YouVersionAPIRequestError.self) { try await YouVersionAPI.Tags.updateTag(label: "faith") }
        await #expect(throws: YouVersionAPIRequestError.self) {
            try await YouVersionAPI.Tags.updateTag(label: "faith", adding: Array(repeating: verse, count: 50), removing: [range])
        }
    }

    @Test
    func writeLimitDoesNotTruncateExistingTags() throws {
        let passages = (1...201).map { ["bible_id": $0, "passage_id": "JHN.3.16"] as [String: Any] }
        let data = try JSONSerialization.data(withJSONObject: ["label": "faith", "status": "public", "passages": passages])
        let tag = try JSONDecoder().decode(YouVersionTag.self, from: data)
        #expect(tag.references.count == 201)
        #expect(tag.references.last?.versionId == 201)
        #expect(tag.status == .public)
    }

    @Test(arguments: ["JHN.3", "JHN.3.1+JHN.3.3", "JHN.3.19-17", "JHN.3.1-\(Int.max)"])
    func rejectsMalformedPassages(passage: String) {
        let data = Data(json.replacingOccurrences(of: "JHN.3.16", with: passage).utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(YouVersionTag.self, from: data) }
    }

    @Test
    func retryAfterPartialDeletionReusesOriginalUUID() async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let id = UUID()
        for status in [503, 204] {
            HTTPMocking.setHandler(token: token) { request in
                #expect(request.url?.query?.contains("request_id=" + id.uuidString) == true)
                return (Data(), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
            }
            do {
                try await YouVersionAPI.Tags.removeTag("faith", from: verse, requestID: id, accessToken: "token", session: session)
                #expect(status == 204)
            } catch YouVersionAPIError.cannotDownload {
                #expect(status == 503)
            }
        }
    }

    @Test(arguments: [400, 401, 403, 404, 422, 503])
    func failedRequestsUseCoreErrors(status: Int) async {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        HTTPMocking.setHandler(token: token) { request in
            (Data(), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }
        await #expect {
            try await YouVersionAPI.Tags.tag(label: "faith", accessToken: "token", session: session)
        } throws: { error in
            (error as? YouVersionAPIError) == (status == 401 || status == 403 ? .notPermitted : .cannotDownload)
        }
    }
}
