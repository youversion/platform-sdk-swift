import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import Testing
import YouVersionPlatformCore

struct AudioBiblesAPITests {
    private let recordingJSON = """
    {"id":"opaque.recording","stable_id":"saved+id","title":"Example Audio Bible","dramatized":true,"has_timings":true,
    "copyright":"Example Audio Credit","organization_id":"84069737-b409-40cc-95d5-c819edbe9a05",
    "bible_ids":[111,222],"language_tag":"en"}
    """
    private let indexedChapterJSON = """
    {"id":"3","passage_id":"JHN.3","title":"3",
    "verses":[{"id":"16","passage_id":"JHN.3.16","title":"16"}]}
    """

    @Test
    func catalogPreservesBibleFilterPaginationAndOrder() async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let pageToken = "next+opaque/=&?% fragment"
        let secondRecording = """
        {"id":"opaque.second","title":"Second recording","dramatized":false,"has_timings":false,
        "copyright":null,"organization_id":null,"bible_ids":[111],"language_tag":"en"}
        """
        let json = """
        {"data":[\(recordingJSON),\(secondRecording)],"total_size":5,"next_page_token":"following+page/="}
        """
        HTTPMocking.setHandler(token: token) { request in
            let url = try #require(request.url)
            let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
            #expect(request.httpMethod == "GET")
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer audio-tests")
            #expect(components.path == "/v1/audio-bibles")
            #expect(components.queryItems == [
                URLQueryItem(name: "bible_id", value: "111"),
                URLQueryItem(name: "page_size", value: "99"),
                URLQueryItem(name: "page_token", value: pageToken)
            ])
            #expect(components.percentEncodedQuery?.contains("next%2Bopaque") == true)
            return try response(url, status: 200, json: json)
        }
        let page = try await YouVersionAPI.AudioBibles.recordings(
            bibleID: 111, pageSize: 99, pageToken: pageToken, accessToken: "audio-tests", session: session
        )

        #expect(page.data.map(\.id) == ["opaque.recording", "opaque.second"])
        #expect(page.totalSize == 5)
        #expect(page.nextPageToken == "following+page/=")
        let first = try #require(page.data.first)
        #expect(first.stableID == "saved+id")
        #expect(first.title == "Example Audio Bible")
        #expect(first.isDramatized)
        #expect(first.hasTimings)
        #expect(first.copyright == "Example Audio Credit")
        #expect(first.organizationID == "84069737-b409-40cc-95d5-c819edbe9a05")
        #expect(first.bibleIDs == [111, 222])
        #expect(first.languageTag == "en")
        let last = try #require(page.data.last)
        #expect(last.stableID == nil)
        #expect(!last.hasTimings)
        #expect(last.copyright == nil)
        #expect(last.organizationID == nil)
    }

    @Test
    func catalogPreservesCombinedFiltersAcrossPages() async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let stableIDs = ["saved+id", "other&key/%= ?"]
        let languageRanges = ["es-MX", "en", "*"]
        let pageToken = "next+opaque/="
        HTTPMocking.setHandler(token: token) { request in
            let url = try #require(request.url)
            let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
            let items = try #require(components.queryItems)
            #expect(components.path == "/v1/audio-bibles")
            #expect(items.filter { $0.name == "stable_ids[]" }.compactMap(\.value) == stableIDs)
            #expect(components.percentEncodedQuery?.contains("saved%2Bid") == true)
            #expect(items.filter { $0.name == "language_ranges[]" }.compactMap(\.value) == languageRanges)
            #expect(items.first { $0.name == "bible_id" }?.value == "111")
            let requestedToken = items.first { $0.name == "page_token" }?.value
            if let requestedToken {
                #expect(requestedToken == pageToken)
                #expect(items.first { $0.name == "page_size" }?.value == "2")
                return try response(url, status: 204)
            }
            #expect(items.first { $0.name == "page_size" }?.value == "1")
            let json = """
            {"data":[\(recordingJSON)],"next_page_token":"\(pageToken)"}
            """
            return try response(url, status: 200, json: json)
        }

        let firstPage = try await YouVersionAPI.AudioBibles.recordings(
            bibleID: 111, languageRanges: languageRanges, stableIDs: stableIDs,
            pageSize: 1, accessToken: "audio-tests", session: session
        )
        #expect(firstPage.data.map(\.languageTag) == ["en"])
        let continuation = try #require(firstPage.nextPageToken)
        let nextPage = try await YouVersionAPI.AudioBibles.recordings(
            bibleID: 111, languageRanges: languageRanges, stableIDs: stableIDs,
            pageSize: 2, pageToken: continuation,
            accessToken: "audio-tests", session: session
        )
        #expect(nextPage.data.isEmpty)
        #expect(nextPage.nextPageToken == nil)
    }

    @Test
    func catalogReturnsEmptyFinalPageForNoContent() async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        HTTPMocking.setHandler(token: token) { request in
            let url = try #require(request.url)
            #expect(url.path == "/v1/audio-bibles")
            #expect(url.query == nil)
            return try response(url, status: 204)
        }

        let page = try await YouVersionAPI.AudioBibles.recordings(accessToken: "audio-tests", session: session)
        #expect(page.data.isEmpty)
        #expect(page.nextPageToken == nil)
        #expect(page.totalSize == nil)
    }

    @Test
    func nullStableIDDoesNotPreventDecoding() throws {
        let json = recordingJSON.replacingOccurrences(of: #""saved+id""#, with: "null")
        let recording = try JSONDecoder().decode(YouVersionAudioBible.self, from: Data(json.utf8))
        #expect(recording.stableID == nil)
        #expect(recording.id == "opaque.recording")
    }

    @Test(arguments: [204, 400, 422])
    func singleStableIDUsesServerValidation(status: Int) async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        HTTPMocking.setHandler(token: token) { request in
            let url = try #require(request.url)
            let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
            #expect(components.queryItems == [URLQueryItem(name: "stable_ids[]", value: "future-format")])
            return try response(url, status: status)
        }
        do {
            let page = try await YouVersionAPI.AudioBibles.recordings(
                stableIDs: ["future-format"], accessToken: "audio-tests", session: session
            )
            #expect(status == 204)
            #expect(page.data.isEmpty && page.nextPageToken == nil && page.totalSize == nil)
        } catch {
            #expect(status != 204)
            #expect(error as? YouVersionAPIError == .cannotDownload)
        }
    }

    @Test(arguments: [0, -1, 100])
    func invalidPageSizeFailsBeforeNetworking(pageSize: Int) async {
        await #expect {
            try await YouVersionAPI.AudioBibles.recordings(pageSize: pageSize)
        } throws: { ($0 as? YouVersionAPIRequestError)?.code == .invalidParameter }
    }

    @Test(arguments: ["signed/id+.value%2F?param#fragment", ".", ".."])
    func recordingIDIsEncodedAsOneResourcePathSegment(id: String) async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        HTTPMocking.setHandler(token: token) { request in
            let url = try #require(request.url)
            let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
            let prefix = "/v1/audio-bibles/"
            #expect(components.percentEncodedPath.hasPrefix(prefix))
            let segment = String(components.percentEncodedPath.dropFirst(prefix.count))
            #expect(!segment.contains("/"))
            #expect(segment.removingPercentEncoding == id)
            #expect(components.query == nil)
            #expect(components.fragment == nil)
            return try response(url, status: 200, json: recordingJSON)
        }

        let recording = try await YouVersionAPI.AudioBibles.recording(
            audioBibleID: id, accessToken: "audio-tests", session: session
        )
        #expect(recording.id == "opaque.recording")
        #expect(recording.stableID == "saved+id")
    }

    @Test
    func indexBooksBookAndChapterListReturnIndexedTextStructure() async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let bookJSON = """
        {"id":"JHN","title":"John","full_title":"The Gospel of John","abbreviation":"Jn",
        "canon":"new_testament","chapters":[\(indexedChapterJSON)],
        "intro":{"id":"INTRO","passage_id":"JHN.INTRO","title":"Intro"}}
        """
        HTTPMocking.setHandler(token: token) { request in
            let url = try #require(request.url)
            let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
            #expect(components.query == nil)
            let path = components.percentEncodedPath
            let prefix = "/v1/audio-bibles/opaque%2Erecording"
            switch path {
            case prefix + "/index":
                return try response(url, status: 200, json: "{\"text_direction\":\"ltr\",\"books\":[\(bookJSON)]}")
            case prefix + "/books":
                return try response(url, status: 200, json: "{\"data\":[\(bookJSON)]}")
            case prefix + "/books/JHN":
                return try response(url, status: 200, json: bookJSON)
            case prefix + "/books/JHN/chapters":
                return try response(url, status: 200, json: "{\"data\":[\(indexedChapterJSON)]}")
            default:
                Issue.record("Unexpected resource path: \(path)")
                throw URLError(.badURL)
            }
        }

        let index = try await YouVersionAPI.AudioBibles.index(
            audioBibleID: "opaque.recording", accessToken: "audio-tests", session: session
        )
        let books = try await YouVersionAPI.AudioBibles.books(
            audioBibleID: "opaque.recording", accessToken: "audio-tests", session: session
        )
        let book = try await YouVersionAPI.AudioBibles.book(
            audioBibleID: "opaque.recording", bookID: "JHN", accessToken: "audio-tests", session: session
        )
        let chapters = try await YouVersionAPI.AudioBibles.chapters(
            audioBibleID: "opaque.recording", bookID: "JHN", accessToken: "audio-tests", session: session
        )

        #expect(index.textDirection == "ltr")
        #expect(index.books?.first?.id == "JHN")
        #expect(books.first?.fullTitle == "The Gospel of John")
        #expect(book.intro?.id == "INTRO")
        #expect(book.chapters?.first?.passageId == "JHN.3")
        #expect(chapters.first?.verses?.first?.passageId == "JHN.3.16")
    }

    @Test(arguments: [true, false])
    func playableChapterDecodesExactSourcesAndOptionalMillisecondTimings(hasTimings: Bool) async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        let timings = hasTimings ? """
            [{"passage_id":"JHN.3.16+JHN.3.18","start_ms":287,"end_ms":6120},
            {"passage_id":"JHN.3.19-20","start_ms":6120,"end_ms":11879}]
            """ : "null"
        let mp3URL = "https://media.example.test/audio/opaque%2Ffile.mp3?signature=a%2Bb"
        let json = """
        {"id":"3","passage_id":"JHN.3","duration_ms":279300,
        "playback_sources":[{"url":"https://media.example.test/audio/manifest.m3u8","format":"hls"},
        {"url":"\(mp3URL)","format":"mp3"},
        {"url":"https://media.example.test/audio/future.ogg","format":"ogg"}],
        "timings":\(timings)}
        """
        HTTPMocking.setHandler(token: token) { request in
            let url = try #require(request.url)
            let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
            #expect(components.percentEncodedPath == "/v1/audio-bibles/opaque%2Erecording/books/JHN/chapters/3")
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer audio-tests")
            return try response(url, status: 200, json: json)
        }

        let chapter = try #require(await YouVersionAPI.AudioBibles.chapter(
            audioBibleID: "opaque.recording", bookID: "JHN", chapterID: "3", accessToken: "audio-tests", session: session
        ))
        #expect(chapter.id == "3")
        #expect(chapter.passageID == "JHN.3")
        #expect(chapter.durationMilliseconds == 279_300)
        #expect(chapter.playbackSources.map(\.format) == ["hls", "mp3", "ogg"])
        #expect(chapter.playbackSources.first { $0.format == "mp3" }?.url.absoluteString == mp3URL)
        if hasTimings {
            #expect(chapter.timings?.map(\.passageID) == ["JHN.3.16+JHN.3.18", "JHN.3.19-20"])
            #expect(chapter.timings?.map(\.startMilliseconds) == [287, 6120])
            #expect(chapter.timings?.map(\.endMilliseconds) == [6120, 11_879])
        } else {
            #expect(chapter.timings == nil)
        }
    }

    @Test
    func missingPlayableChapterReturnsNilButMissingIndexThrows() async throws {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        HTTPMocking.setHandler(token: token) { request in
            try response(#require(request.url), status: 404, json: #"{"message":"Not found"}"#)
        }

        let chapter = try await YouVersionAPI.AudioBibles.chapter(
            audioBibleID: "absent", bookID: "JHN", chapterID: "3", accessToken: "audio-tests", session: session
        )
        #expect(chapter == nil)
        await #expect {
            try await YouVersionAPI.AudioBibles.index(audioBibleID: "absent", accessToken: "audio-tests", session: session)
        } throws: { ($0 as? YouVersionAPIError) == .cannotDownload }
    }

    @Test(arguments: [204, 403, 429, 500])
    func otherChapterFailuresPropagate(status: Int) async {
        let (session, token) = HTTPMocking.makeSession()
        defer { HTTPMocking.clear(token: token) }
        HTTPMocking.setHandler(token: token) { request in
            try response(#require(request.url), status: status)
        }

        await #expect {
            try await YouVersionAPI.AudioBibles.chapter(
                audioBibleID: "opaque", bookID: "JHN", chapterID: "3", accessToken: "audio-tests", session: session
            )
        } throws: { error in
            (error as? YouVersionAPIError) == (status == 403 ? .notPermitted : .cannotDownload)
        }
    }

    @Test
    func anEmptyResourceIdentifierFailsBeforeNetworking() async {
        await #expect {
            try await YouVersionAPI.AudioBibles.chapter(audioBibleID: "opaque", bookID: "JHN", chapterID: "")
        } throws: { ($0 as? YouVersionAPIRequestError)?.code == .invalidParameter }
    }

    private func response(_ url: URL, status: Int, json: String = "") throws -> (Data, URLResponse) {
        let response = try #require(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
        return (Data(json.utf8), response)
    }
}
