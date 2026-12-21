import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public extension YouVersionAPI {
    /// Lists Audio Bible recordings and resolves their indexed and playable chapters.
    struct AudioBibles {
        private init() {}

        /// Returns accessible recordings in catalog order, or rank order when `bibleID` is supplied.
        ///
        /// Pass ordered `languageRanges` to filter recordings by their language tag.
        /// The server returns recordings from the first range that matches any recordings.
        /// For example, `["es-MX", "en"]` falls back to English. The range `es` matches
        /// `es` and tags such as `es-MX`. Use `*` to match all languages or omit the filter
        /// with an empty array. You can combine `languageRanges` with `bibleID`.
        ///
        /// Pass the returned continuation token as `pageToken` with the same `bibleID` and ordered
        /// `languageRanges`. You may change `pageSize` (1...99, default 25) between pages.
        /// HTTP 204 returns an empty final page.
        public static func recordings(
            bibleID: Int? = nil,
            languageRanges: [String] = [],
            pageSize: Int? = nil,
            pageToken: String? = nil,
            accessToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionAudioBibleCollection {
            try await recordings(
                bibleID: bibleID, languageRanges: languageRanges, stableIDs: [], pageSize: pageSize,
                pageToken: pageToken, accessToken: accessToken, session: session
            )
        }

        /// Returns accessible recordings matching any of up to 50 opaque stable IDs, in server order.
        /// An empty array omits the filter. Inaccessible or unknown IDs match nothing.
        /// Combine with `bibleID` and ordered `languageRanges`. Use each result's current `id` for playback.
        /// The server rejects malformed IDs or more than 50 values with HTTP 422.
        ///
        /// Pass the returned continuation token as `pageToken`. Keep `bibleID`,
        /// `languageRanges` (including order) and the set of `stableIDs` unchanged across pages to avoid HTTP 400.
        /// You can change `pageSize` between requests.
        /// `pageSize` must be 1...99. Omit it to use the server default of 25. HTTP 204 returns an empty final page.
        public static func recordings(
            bibleID: Int? = nil,
            languageRanges: [String] = [],
            stableIDs: [String],
            pageSize: Int? = nil,
            pageToken: String? = nil,
            accessToken providedToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionAudioBibleCollection {
            guard pageSize.map({ (1...99).contains($0) }) ?? true else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            guard let url = URLBuilder.audioBiblesURL(
                bibleID: bibleID, languageRanges: languageRanges, stableIDs: stableIDs,
                pageSize: pageSize, pageToken: pageToken
            ) else {
                throw URLError(.badURL)
            }
            guard let data = try await YouVersionAPI.dataIfPresent(
                at: url,
                accessToken: await YouVersionAPI.accessToken(providedToken: providedToken, session: session),
                session: session
            ) else {
                return YouVersionAudioBibleCollection(data: [], nextPageToken: nil, totalSize: nil)
            }
            return try JSONDecoder().decode(YouVersionAudioBibleCollection.self, from: data)
        }

        /// Returns metadata for an accessible recording using its catalog ID.
        public static func recording(
            audioBibleID: String,
            accessToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionAudioBible {
            try await resource(audioBibleID: audioBibleID, accessToken: accessToken, session: session)
        }

        /// Returns the recording's books, chapters and verses. An indexed chapter may lack audio.
        public static func index(
            audioBibleID: String,
            accessToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionAudioBibleIndex {
            try await resource(audioBibleID: audioBibleID, path: ["index"], accessToken: accessToken, session: session)
        }

        /// Returns the books in the recording. A partly recorded book can include chapters without audio.
        public static func books(
            audioBibleID: String,
            accessToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> [BibleBook] {
            let response: Collection<BibleBook> = try await resource(
                audioBibleID: audioBibleID, path: ["books"], accessToken: accessToken, session: session
            )
            return response.data
        }

        /// Returns one indexed book. Consult the playable chapter resource before offering playback.
        public static func book(
            audioBibleID: String,
            bookID: String,
            accessToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> BibleBook {
            try await resource(
                audioBibleID: audioBibleID, path: ["books", bookID], accessToken: accessToken, session: session
            )
        }

        /// Returns the indexed chapters of a book. The list can include chapters without audio.
        public static func chapters(
            audioBibleID: String,
            bookID: String,
            accessToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> [BibleChapter] {
            let response: Collection<BibleChapter> = try await resource(
                audioBibleID: audioBibleID, path: ["books", bookID, "chapters"], accessToken: accessToken, session: session
            )
            return response.data
        }

        /// Returns a playable chapter with its seekable sources and optional verse timings.
        ///
        /// Returns nil on HTTP 404 when the recording or chapter is unavailable to the app.
        public static func chapter(
            audioBibleID: String,
            bookID: String,
            chapterID: String,
            accessToken providedToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionAudioBibleChapter? {
            let url = try resourceURL(audioBibleID: audioBibleID, path: ["books", bookID, "chapters", chapterID])
            guard let data = try await YouVersionAPI.dataIfPresent(
                at: url,
                accessToken: await YouVersionAPI.accessToken(providedToken: providedToken, session: session),
                session: session,
                emptyStatus: 404
            ) else {
                return nil
            }
            return try JSONDecoder().decode(YouVersionAudioBibleChapter.self, from: data)
        }

        private static func resource<Value: Decodable>(
            audioBibleID: String,
            path: [String] = [],
            accessToken providedToken: String?,
            session: URLSession
        ) async throws -> Value {
            let url = try resourceURL(audioBibleID: audioBibleID, path: path)
            let data = try await YouVersionAPI.data(
                at: url,
                accessToken: await YouVersionAPI.accessToken(providedToken: providedToken, session: session),
                session: session
            )
            return try JSONDecoder().decode(Value.self, from: data)
        }

        private static func resourceURL(audioBibleID: String, path: [String]) throws -> URL {
            guard !audioBibleID.isEmpty && path.allSatisfy({ !$0.isEmpty }) else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            guard let url = URLBuilder.audioBibleURL(id: audioBibleID, path: path) else {
                throw URLError(.badURL)
            }
            return url
        }

        private struct Collection<Item: Decodable>: Decodable {
            let data: [Item]
        }
    }
}
