import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public extension YouVersionAPI {
    /// Authenticated Notes endpoints. Sign in with `read_notes` and/or `write_notes` permissions.
    struct Notes {
        /// Returns one page of the signed-in user's notes, optionally restricted to a Bible version.
        /// Requires `read_notes`. Nil `bibleID` returns all versions, including unattached notes.
        /// Page size must be 1...99; nil uses 25. Follow every non-nil continuation token, even on empty pages.
        /// Keep filters unchanged across pages; `pageSize` may vary. HTTP 204 returns an empty final page.
        public static func notes(
            bibleID: Int? = nil,
            pageSize: Int? = nil,
            pageToken: String? = nil,
            accessToken providedToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionNoteCollection {
            try await notesPage(bibleID: bibleID, passageID: nil, pageSize: pageSize, pageToken: pageToken, accessToken: providedToken, session: session)
        }

        /// Returns notes overlapping the selected verses, ranges, or chapter in one Bible version.
        /// Set `forAnyBibleVersion` to true to match that passage across all Bible versions; the default false restricts results to the references’ version.
        /// References must be nonempty and share a version, book, and chapter. Gaps are preserved.
        /// Requires `read_notes`. Pagination follows the same rules as `notes(bibleID:pageSize:pageToken:accessToken:session:)`.
        public static func notes(
            references: [BibleReference],
            forAnyBibleVersion: Bool = false,
            pageSize: Int? = nil,
            pageToken: String? = nil,
            accessToken providedToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionNoteCollection {
            guard let passageID = NotePassage.queryPassageID(for: references) else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            return try await notesPage(
                bibleID: forAnyBibleVersion ? nil : references[0].versionId, passageID: passageID,
                pageSize: pageSize, pageToken: pageToken, accessToken: providedToken, session: session
            )
        }

        private static func notesPage(
            bibleID: Int?, passageID: String?, pageSize: Int?, pageToken: String?,
            accessToken providedToken: String?, session: URLSession
        ) async throws -> YouVersionNoteCollection {
            guard pageSize.map({ (1...99).contains($0) }) ?? true else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            let response = try await YouVersionAPI.authenticatedResponse(
                url: URLBuilder.notesURL(bibleID: bibleID, passageID: passageID, pageSize: pageSize, pageToken: pageToken),
                accessToken: providedToken,
                session: session,
                successStatuses: [200, 204]
            )
            if response.statusCode == 204 {
                return YouVersionNoteCollection(notes: [], nextPageToken: nil)
            }
            return try JSONDecoder().decode(YouVersionNoteCollection.self, from: response.data)
        }

        /// Returns a note owned by the signed-in user. Requires `read_notes`.
        /// Throws for an empty ID, missing authentication, HTTP failure, or malformed response.
        public static func note(
            id: String,
            accessToken providedToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionNote {
            guard !id.isEmpty else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            let response = try await YouVersionAPI.authenticatedResponse(
                url: URLBuilder.noteURL(id: id), accessToken: providedToken, session: session
            )
            return try JSONDecoder().decode(YouVersionNote.self, from: response.data)
        }

        /// Creates a note and returns its server representation. Requires `write_notes`.
        /// Reuse the same request value for retries so its `requestID` remains unchanged.
        /// The API requires nonempty note content.
        /// Throws `YouVersionAPIRequestError` for empty or invalid reference selections. Other failures
        /// include missing authentication, HTTP failure, or malformed responses.
        public static func createNote(
            _ note: YouVersionNoteCreateRequest,
            accessToken providedToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionNote {
            let response = try await YouVersionAPI.authenticatedResponse(
                url: URLBuilder.notesURL(bibleID: nil, passageID: nil, pageSize: nil, pageToken: nil),
                accessToken: providedToken,
                session: session,
                method: "POST",
                body: try JSONEncoder().encode(note),
                successStatuses: [201]
            )
            return try JSONDecoder().decode(YouVersionNote.self, from: response.data)
        }

        /// Partially updates a note and returns its server representation. Requires `write_notes`.
        /// Omitted fields retain their values; `.clear` sends explicit null for nullable fields.
        /// Throws `YouVersionAPIRequestError` for an empty ID, update, or content, or an empty or invalid
        /// replacement reference selection. Authentication, HTTP, and decoding failures also throw.
        /// Other value constraints are validated by the server.
        public static func updateNote(
            id: String,
            update: YouVersionNoteUpdate,
            accessToken providedToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionNote {
            guard !id.isEmpty && !update.isEmpty && update.content?.isEmpty != true else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            let response = try await YouVersionAPI.authenticatedResponse(
                url: URLBuilder.noteURL(id: id),
                accessToken: providedToken,
                session: session,
                method: "PATCH",
                body: try JSONEncoder().encode(update)
            )
            return try JSONDecoder().decode(YouVersionNote.self, from: response.data)
        }

        /// Deletes a note owned by the signed-in user. Requires `write_notes`.
        /// Succeeds on HTTP 204. Throws for an empty ID, missing authentication, or HTTP failure.
        public static func deleteNote(
            id: String,
            accessToken providedToken: String? = nil,
            session: URLSession = .shared
        ) async throws {
            guard !id.isEmpty else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            _ = try await YouVersionAPI.authenticatedResponse(
                url: URLBuilder.noteURL(id: id), accessToken: providedToken, session: session,
                method: "DELETE", successStatuses: [204]
            )
        }
    }
}
