import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public extension YouVersionAPI {
    /// Authenticated passage tags. Supply labels as plain text, without percent encoding.
    struct Tags {
        /// Lists tags with optional verse or range filtering. Requires `read_tags`.
        /// Keep the filter unchanged across pages. Page size defaults to 25 and must be 1...99.
        public static func tags(
            reference: BibleReference? = nil,
            pageSize: Int? = nil,
            pageToken: String? = nil,
            accessToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionTagCollection {
            guard pageSize.map({ (1...99).contains($0) }) ?? true else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            let response = try await YouVersionAPI.authenticatedResponse(
                url: URLBuilder.tagsURL(passage: reference.map(TagPassage.init), pageSize: pageSize, pageToken: pageToken),
                accessToken: accessToken, session: session, successStatuses: [200, 204]
            )
            if response.statusCode == 204 {
                return YouVersionTagCollection(tags: [], totalSize: nil, nextPageToken: nil)
            }
            return try JSONDecoder().decode(YouVersionTagCollection.self, from: response.data)
        }

        /// Returns a tag with all its listed passages. Requires `read_tags`.
        public static func tag(
            label: String, accessToken: String? = nil, session: URLSession = .shared
        ) async throws -> YouVersionTag {
            guard !label.isEmpty else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            let response = try await YouVersionAPI.authenticatedResponse(
                url: URLBuilder.tagsURL(label: label), accessToken: accessToken, session: session
            )
            return try JSONDecoder().decode(YouVersionTag.self, from: response.data)
        }

        /// Applies a tag, creating it if needed. An existing association also succeeds. Requires `write_tags`.
        /// The server rejects new associations when a tag already has 200 passages.
        @discardableResult
        public static func applyTag(
            _ label: String, to reference: BibleReference, status: YouVersionTag.Status? = nil,
            accessToken: String? = nil, session: URLSession = .shared
        ) async throws -> YouVersionTag {
            guard !label.isEmpty else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            let passage = try TagPassage(reference)
            let body = Application(label: label, bibleID: passage.bibleID, passageID: passage.passageID, status: status)
            let response = try await YouVersionAPI.authenticatedResponse(
                url: URLBuilder.tagsURL(), accessToken: accessToken, session: session,
                method: "POST", body: JSONEncoder().encode(body), successStatuses: [200, 201]
            )
            return try JSONDecoder().decode(YouVersionTag.self, from: response.data)
        }

        /// Applies up to 50 passage changes and returns the updated tag. Requires `write_tags`.
        /// Additions run first, so removals cannot make room under the 200-passage limit.
        /// Changes may partially succeed. Read the tag again before modifying a failed update.
        @discardableResult
        public static func updateTag(
            label: String, adding: [BibleReference] = [], removing: [BibleReference] = [],
            accessToken: String? = nil, session: URLSession = .shared
        ) async throws -> YouVersionTag {
            guard !label.isEmpty && (1...50).contains(adding.count + removing.count) else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            let changes = try Changes(
                additions: adding.isEmpty ? nil : adding.map(TagPassage.init),
                removals: removing.isEmpty ? nil : removing.map(TagPassage.init)
            )
            let response = try await YouVersionAPI.authenticatedResponse(
                url: URLBuilder.tagsURL(label: label), accessToken: accessToken, session: session,
                method: "PATCH", body: JSONEncoder().encode(changes)
            )
            return try JSONDecoder().decode(YouVersionTag.self, from: response.data)
        }

        /// Removes the tag from one passage. Requires `write_tags`. Supply the same UUID for retries.
        public static func removeTag(
            _ label: String, from reference: BibleReference, requestID: UUID = UUID(),
            accessToken: String? = nil, session: URLSession = .shared
        ) async throws {
            try await delete(label, passage: TagPassage(reference), requestID: requestID, accessToken: accessToken, session: session)
        }

        /// Removes the tag from every listed passage. Requires `write_tags`.
        /// Removal can partially succeed. Supply the same UUID for retries.
        public static func deleteTag(
            label: String, requestID: UUID = UUID(), accessToken: String? = nil, session: URLSession = .shared
        ) async throws {
            try await delete(label, passage: nil, requestID: requestID, accessToken: accessToken, session: session)
        }

        private static func delete(
            _ label: String, passage: TagPassage?, requestID: UUID, accessToken: String?, session: URLSession
        ) async throws {
            guard !label.isEmpty else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            _ = try await YouVersionAPI.authenticatedResponse(
                url: URLBuilder.tagsURL(label: label, passage: passage, requestID: requestID),
                accessToken: accessToken, session: session, method: "DELETE", successStatuses: [204]
            )
        }

        private struct Application: Encodable {
            let label: String
            let bibleID: Int
            let passageID: String
            let status: YouVersionTag.Status?

            enum CodingKeys: String, CodingKey {
                case label, status
                case bibleID = "bible_id"
                case passageID = "passage_id"
            }
        }

        private struct Changes: Encodable {
            let additions: [TagPassage]?
            let removals: [TagPassage]?

            enum CodingKeys: String, CodingKey {
                case additions = "add_passages"
                case removals = "remove_passages"
            }
        }
    }
}
