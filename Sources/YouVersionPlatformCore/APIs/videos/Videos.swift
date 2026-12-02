import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public extension YouVersionAPI {
    /// Accessible videos, organization playlists and video metadata.
    struct Videos {
        private init() {}

        /// Returns one page of videos accessible to the calling app, across all publishers.
        /// - Parameters:
        ///   - languageTag: HTTP language preferences, such as `en-US,en;q=0.9`, or nil to leave them unspecified.
        ///   - pageSize: A page size from 1 through 99, or nil for the server default, 25.
        ///   - pageToken: The previous page's continuation token. Keep the language preference unchanged;
        ///     page size may change. Continue while a token is present, including on empty pages.
        ///   - accessToken: An optional access token; otherwise uses and refreshes the configured token.
        ///   - session: The URL session used for the request.
        /// - Returns: Full video resources with ready-to-use thumbnails, or an empty final page for HTTP 204.
        /// - Throws: Invalid parameters, authentication, HTTP, network, or decoding errors.
        public static func videos(
            forLanguageTag languageTag: String? = nil,
            pageSize: Int? = nil,
            pageToken: String? = nil,
            accessToken providedToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionVideoCollection {
            guard pageSize.map({ (1...99).contains($0) }) ?? true else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            guard let url = URLBuilder.videosURL(pageSize: pageSize, pageToken: pageToken) else {
                throw URLError(.badURL)
            }
            guard let data = try await YouVersionAPI.dataIfPresent(
                at: url, accessToken: await YouVersionAPI.accessToken(providedToken: providedToken, session: session),
                session: session, headers: requestHeaders(languageTag: languageTag)
            ) else {
                return YouVersionVideoCollection(videos: [], nextPageToken: nil, totalSize: 0)
            }
            let page = try JSONDecoder().decode(YouVersionVideoCollection.self, from: data)
            return YouVersionVideoCollection(
                videos: try page.videos.map { try resolvedVideo($0) },
                nextPageToken: page.nextPageToken, totalSize: page.totalSize
            )
        }

        /// Returns one page of playlists, optionally limited to selected fields.
        /// Supported fields are `id`, `title`, `description`, `type`, `total`, and `videos`.
        /// Pass `nil` for `fields` to request all the fields. Omitted fields remain `nil`.
        /// Pass a numeric page size from `"1"` through `"99"`, or `"*"` with one to three selected fields
        /// to request all remaining playlists. A continuation token may be supplied with either form.
        /// Omit the page size to receive the server default. Keep the same fields and page size when continuing a page.
        /// Pass `forLanguageTag` for HTTP language preferences, such as `en-US,en;q=0.9`; nil leaves them unspecified.
        /// Reuse the language preference from localized results and across continuation requests.
        /// HTTP and decoding failures are thrown.
        public static func playlists(
            organizationID: String,
            fields: [String]? = nil,
            forLanguageTag languageTag: String? = nil,
            pageSize: String? = nil,
            pageToken: String? = nil,
            accessToken providedToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionVideoPlaylistCollection {
            let allowedFields: Set<String> = ["id", "title", "description", "type", "total", "videos"]
            let isValidFields = fields.map { !$0.isEmpty && $0.allSatisfy(allowedFields.contains) } ?? true
            let isValidPageSize = pageSize.map { value in
                value == "*" ? (fields.map { !$0.isEmpty && $0.count <= 3 } ?? false)
                    : (Int(value).map { (1...99).contains($0) && String($0) == value } ?? false)
            } ?? true
            guard !organizationID.isEmpty && isValidFields && isValidPageSize else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            guard let url = URLBuilder.videoPlaylistsURL(
                organizationID: organizationID, fields: fields, pageSize: pageSize, pageToken: pageToken
            ) else {
                throw URLError(.badURL)
            }
            guard let data = try await YouVersionAPI.dataIfPresent(
                at: url, accessToken: await YouVersionAPI.accessToken(providedToken: providedToken, session: session), session: session,
                headers: requestHeaders(languageTag: languageTag)
            ) else {
                return YouVersionVideoPlaylistCollection(playlists: [], nextPageToken: nil)
            }
            return try JSONDecoder().decode(YouVersionVideoPlaylistCollection.self, from: data)
        }

        /// Returns one playlist in its organization context.
        /// Uses the configured app key and optional access token.
        /// Pass `forLanguageTag` for HTTP language preferences, such as `en-US,en;q=0.9`; nil leaves them unspecified.
        /// Reuse the language preference from localized results and across continuation requests.
        /// HTTP and decoding failures are thrown.
        public static func playlist(
            organizationID: String,
            id: Int,
            forLanguageTag languageTag: String? = nil,
            accessToken providedToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionVideoPlaylist {
            guard !organizationID.isEmpty else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            guard let url = URLBuilder.videoPlaylistURL(organizationID: organizationID, id: id) else {
                throw URLError(.badURL)
            }
            let data = try await YouVersionAPI.data(
                at: url, accessToken: await YouVersionAPI.accessToken(providedToken: providedToken, session: session), session: session,
                headers: requestHeaders(languageTag: languageTag)
            )
            return try JSONDecoder().decode(YouVersionVideoPlaylist.self, from: data)
        }

        /// Resolves a video ID to metadata, thumbnail information, and playback URLs.
        /// The optional thumbnail size is `thumb`, `card`, or `full`; omit it for full size.
        /// An unknown ID (HTTP 404) throws `YouVersionAPIError.cannotDownload`.
        /// Uses the configured app key and optional access token.
        /// Pass `forLanguageTag` for HTTP language preferences, such as `en-US,en;q=0.9`; nil leaves them unspecified.
        /// Reuse the language preference from localized results and across continuation requests.
        /// HTTP and decoding failures are thrown.
        public static func video(
            id: String,
            size: String? = nil,
            forLanguageTag languageTag: String? = nil,
            accessToken providedToken: String? = nil,
            session: URLSession = .shared
        ) async throws -> YouVersionVideo {
            guard !id.isEmpty && (size.map { ["thumb", "card", "full"].contains($0) } ?? true) else {
                throw YouVersionAPIRequestError(code: .invalidParameter)
            }
            guard let url = URLBuilder.videoURL(id: id) else {
                throw URLError(.badURL)
            }
            let data = try await YouVersionAPI.data(
                at: url, accessToken: await YouVersionAPI.accessToken(providedToken: providedToken, session: session), session: session,
                headers: requestHeaders(languageTag: languageTag)
            )
            return try resolvedVideo(JSONDecoder().decode(YouVersionVideo.self, from: data), size: size)
        }

        private static func requestHeaders(languageTag: String?) -> [String: String] {
            var headers = ["Accept": "application/json"]
            headers["Accept-Language"] = languageTag
            return headers
        }

        /// Resolves thumbnail sizing for a video returned by metadata, a collection, or search.
        static func resolvedVideo(_ video: YouVersionVideo, size: String? = nil) throws -> YouVersionVideo {
            var result = video
            guard let thumbnailURL = result.thumbnail?.url else {
                return result
            }
            guard var components = URLComponents(url: thumbnailURL, resolvingAgainstBaseURL: false) else {
                throw URLError(.badURL)
            }
            var queryItems = components.percentEncodedQueryItems?.filter { $0.name != "size" } ?? []
            if let size {
                queryItems.append(URLQueryItem(name: "size", value: size))
            }
            components.percentEncodedQueryItems = queryItems.isEmpty ? nil : queryItems
            guard let url = components.url else {
                throw URLError(.badURL)
            }
            result.thumbnail?.url = url
            return result
        }
    }
}
