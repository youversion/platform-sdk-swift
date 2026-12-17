import Foundation

public enum URLBuilder {

    private static var baseURLComponents: URLComponents {
        var components = URLComponents()
        components.scheme = "https"
        components.host = YouVersionPlatformConfiguration.apiHost
        return components
    }

    private static func url(pathSegments: [String], queryItems: [URLQueryItem] = []) -> URL? {
        let allowedCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_~"))
        let encodedSegments = pathSegments.compactMap { $0.addingPercentEncoding(withAllowedCharacters: allowedCharacters) }
        guard encodedSegments.count == pathSegments.count else {
            return nil
        }
        var components = baseURLComponents
        components.percentEncodedPath = "/" + encodedSegments.joined(separator: "/")
        components.queryItems = queryItems.isEmpty ? nil : queryItems
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return components.url
    }

    /// Returns the Audio Bible catalog URL with filters in the caller's order and an opaque page token.
    static func audioBiblesURL(
        bibleID: Int?, languageRanges: [String], pageSize: Int?, pageToken: String?
    ) -> URL? {
        var queryItems = languageRanges.map { URLQueryItem(name: "language_ranges[]", value: $0) }
        if let bibleID { queryItems.append(URLQueryItem(name: "bible_id", value: String(bibleID))) }
        if let pageSize { queryItems.append(URLQueryItem(name: "page_size", value: String(pageSize))) }
        if let pageToken { queryItems.append(URLQueryItem(name: "page_token", value: pageToken)) }
        return url(pathSegments: ["v1", "audio-bibles"], queryItems: queryItems)
    }

    /// Returns an Audio Bible resource URL treating each ID as an independent path segment.
    static func audioBibleURL(id: String, path: [String]) -> URL? {
        url(pathSegments: ["v1", "audio-bibles", id] + path)
    }

    /// Returns a collection URL while preserving the caller's filter order and opaque page token.
    static func imagesURL(
        passageID: String?,
        languageRanges: [String],
        pageSize: Int?,
        pageToken: String?
    ) -> URL? {
        var queryItems = languageRanges.map { URLQueryItem(name: "language_ranges[]", value: $0) }
        if let passageID {
            queryItems.append(URLQueryItem(name: "passage_id", value: passageID))
        }
        if let pageSize {
            queryItems.append(URLQueryItem(name: "page_size", value: String(pageSize)))
        }
        if let pageToken {
            queryItems.append(URLQueryItem(name: "page_token", value: pageToken))
        }
        return url(pathSegments: ["v1", "images"], queryItems: queryItems)
    }

    /// Returns a detail URL with the ID encoded as a single path segment.
    static func imageURL(id: String) -> URL? {
        url(pathSegments: ["v1", "images", id])
    }

    /// Encodes a tag label as one path segment and keeps passage filters paired.
    static func tagsURL(
        label: String? = nil, passage: TagPassage? = nil, pageSize: Int? = nil,
        pageToken: String? = nil, requestID: UUID? = nil
    ) -> URL? {
        var path = ["v1-beta", "tags"]
        if let label { path.append(label) }
        var queryItems: [URLQueryItem] = []
        if let passage {
            queryItems.append(URLQueryItem(name: "bible_id", value: String(passage.bibleID)))
            queryItems.append(URLQueryItem(name: "passage_id", value: passage.passageID))
        }
        if let pageSize { queryItems.append(URLQueryItem(name: "page_size", value: String(pageSize))) }
        if let pageToken { queryItems.append(URLQueryItem(name: "page_token", value: pageToken)) }
        if let requestID { queryItems.append(URLQueryItem(name: "request_id", value: requestID.uuidString)) }
        return url(pathSegments: path, queryItems: queryItems)
    }

    /// Returns the Notes collection URL, preserving the opaque continuation token.
    static func notesURL(bibleID: Int?, passageID: String?, pageSize: Int?, pageToken: String?) -> URL? {
        var queryItems: [URLQueryItem] = []
        if let bibleID { queryItems.append(URLQueryItem(name: "bible_id", value: String(bibleID))) }
        if let passageID { queryItems.append(URLQueryItem(name: "passage_id", value: passageID)) }
        if let pageSize { queryItems.append(URLQueryItem(name: "page_size", value: String(pageSize))) }
        if let pageToken { queryItems.append(URLQueryItem(name: "page_token", value: pageToken)) }
        return url(pathSegments: ["v1", "notes"], queryItems: queryItems)
    }

    /// Returns a note URL with the opaque ID encoded as a single path segment.
    static func noteURL(id: String) -> URL? {
        url(pathSegments: ["v1", "notes", id])
    }

    /// Returns a playlist field-selection URL with an optional numeric or wildcard page size.
    static func videoPlaylistsURL(organizationID: String, fields: [String]? = nil, pageSize: String?, pageToken: String?) -> URL? {
        var queryItems = (fields ?? []).map { URLQueryItem(name: "fields[]", value: $0) }
        if let pageSize {
            queryItems.append(URLQueryItem(name: "page_size", value: pageSize))
        }
        if let pageToken { queryItems.append(URLQueryItem(name: "page_token", value: pageToken)) }
        return url(pathSegments: ["v1", "organizations", organizationID, "playlists"], queryItems: queryItems)
    }

    /// Returns a playlist resource URL within its organization.
    static func videoPlaylistURL(organizationID: String, id: Int) -> URL? {
        url(pathSegments: ["v1", "organizations", organizationID, "playlists", String(id)])
    }

    /// Returns the accessible video collection URL with optional pagination.
    static func videosURL(pageSize: Int?, pageToken: String?) -> URL? {
        var queryItems: [URLQueryItem] = []
        if let pageSize {
            queryItems.append(URLQueryItem(name: "page_size", value: String(pageSize)))
        }
        if let pageToken {
            queryItems.append(URLQueryItem(name: "page_token", value: pageToken))
        }
        return url(pathSegments: ["v1", "videos"], queryItems: queryItems)
    }

    /// Returns a video URL with the ID encoded as a single path segment.
    static func videoURL(id: String) -> URL? {
        url(pathSegments: ["v1", "videos", id])
    }

    /// Returns an image-search URL with optional page size and continuation token.
    static func searchImagesURL(
        query: String,
        bibleID: Int,
        pageSize: Int?,
        pageToken: String?
    ) -> URL? {
        var components = baseURLComponents
        components.path = "/v1/search-images"
        var queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "bible_id", value: String(bibleID))
        ]
        if let pageSize {
            queryItems.append(URLQueryItem(name: "page_size", value: String(pageSize)))
        }
        if let pageToken {
            queryItems.append(URLQueryItem(name: "page_token", value: pageToken))
        }
        components.queryItems = queryItems
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return components.url
    }

    /// Returns a video-search URL preserving repeated organization filters and opaque continuation tokens.
    static func searchVideosURL(query: String, organizationIDs: [String], pageSize: Int?, pageToken: String?) -> URL? {
        var queryItems = [URLQueryItem(name: "query", value: query)]
            + organizationIDs.map { URLQueryItem(name: "organization_ids[]", value: $0) }
        if let pageSize {
            queryItems.append(URLQueryItem(name: "page_size", value: String(pageSize)))
        }
        if let pageToken {
            queryItems.append(URLQueryItem(name: "page_token", value: pageToken))
        }
        return url(pathSegments: ["v1", "search-videos"], queryItems: queryItems)
    }

    static func userURL(accessToken: String) -> URL? {
        var components = baseURLComponents
        components.path = "/auth/me"
        components.queryItems = [
            URLQueryItem(name: "lat", value: accessToken)
        ]
        return components.url
    }

    static func authorizeURL(queryItems: [URLQueryItem]) -> URL? {
        var components = baseURLComponents
        components.path = "/auth/authorize"
        components.queryItems = queryItems
        return components.url
    }

    static func authCallbackURL(queryItems: [URLQueryItem]) -> URL? {
        var components = baseURLComponents
        components.path = "/auth/callback"
        components.queryItems = queryItems
        return components.url
    }

    static var authTokenURL: URL? {
        var components = baseURLComponents
        components.path = "/auth/token"
        return components.url
    }

    public static func dataExchangeTokenURL(appKey: String) -> URL? {
        var components = baseURLComponents
        components.path = "/data-exchange/token"
        components.queryItems = [
            URLQueryItem(name: "app-key", value: appKey)
        ]
        return components.url
    }

    public static func dataExchangeURL(token: String, appKey: String) -> URL? {
        var components = baseURLComponents
        components.path = "/data-exchange"
        components.queryItems = [
            URLQueryItem(name: "token", value: token),
            URLQueryItem(name: "app_key", value: appKey),
            URLQueryItem(name: "x-yvp-app-key", value: appKey)
        ]
        return components.url
    }

    public static func organizationsURL(id: String) -> URL? {
        var components = baseURLComponents
        components.path = "/v1/organizations/\(id)"
        return components.url
    }

    public static func votdURL(dayOfYear: Int) -> URL? {
        votdURL(dayOfYear: dayOfYear, languageRanges: [])
    }

    /// Returns a single-day URL that sends each language range as a repeated `language_ranges[]` item.
    static func votdURL(dayOfYear: Int, languageRanges: [String]) -> URL? {
        votdURL(path: "/v1/verse-of-the-days/\(dayOfYear)", languageRanges: languageRanges)
    }

    /// Returns a full-year URL that sends each language range as a repeated `language_ranges[]` item.
    static func votdCollectionURL(languageRanges: [String]) -> URL? {
        votdURL(path: "/v1/verse-of-the-days", languageRanges: languageRanges)
    }

    private static func votdURL(path: String, languageRanges: [String]) -> URL? {
        var components = baseURLComponents
        components.path = path
        let queryItems = languageRanges.map { URLQueryItem(name: "language_ranges[]", value: $0) }
        components.queryItems = queryItems.isEmpty ? nil : queryItems
        components.percentEncodedQuery = components.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return components.url
    }

    public static func versionURL(versionId: Int) -> URL? {
        var components = baseURLComponents
        components.path = "/v1/bibles/\(versionId)"
        return components.url
    }

    public static func versionIndexURL(versionId: Int) -> URL? {
        var components = baseURLComponents
        components.path = "/v1/bibles/\(versionId)/index"
        return components.url
    }

    public static func versionBooksURL(versionId: Int) -> URL? {
        var components = baseURLComponents
        components.path = "/v1/bibles/\(versionId)/books"
        return components.url
    }

    public static func versionBookChaptersURL(versionId: Int, book: String) -> URL? {
        var components = baseURLComponents
        components.path = "/v1/bibles/\(versionId)/books/\(book)/chapters"
        return components.url
    }

    /// URL to fetch text and metadata for a given BibleReference. "format" must be "text" or "html".
    public static func passageURL(reference: BibleReference, format: String = "text") -> URL? {
        var components = baseURLComponents
        components.path = "/v1/bibles/\(reference.versionId)/passages/\(reference.passageId)"
        components.queryItems = [
            URLQueryItem(name: "format", value: format),
            URLQueryItem(name: "include_notes", value: "true"),
            URLQueryItem(name: "include_headings", value: "true")
        ]
        return components.url
    }

    /// URL to fetch text and metadata for a given BibleReference. "format" must be "text" or "html".
    public static func passageIntroURL(versionId: Int, passageId: String, format: String = "html") -> URL? {
        var components = baseURLComponents
        components.path = "/v1/bibles/\(versionId)/passages/\(passageId)"
        components.queryItems = [
            URLQueryItem(name: "format", value: format),
            URLQueryItem(name: "include_notes", value: "true"),
            URLQueryItem(name: "include_headings", value: "true")
        ]
        return components.url
    }

    static func searchVersesURL(
        query: String,
        bibleID: Int,
        userIntent: YouVersionSearchUserIntent,
        pageSize: Int?,
        pageToken: String?
    ) -> URL? {
        var components = baseURLComponents
        components.path = "/v1/search-verses"
        var queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "bible_id", value: String(bibleID)),
            URLQueryItem(name: "user_intent", value: userIntent.rawValue)
        ]
        if let pageSize {
            queryItems.append(URLQueryItem(name: "page_size", value: String(pageSize)))
        }
        if let pageToken {
            queryItems.append(URLQueryItem(name: "page_token", value: pageToken))
        }
        components.queryItems = queryItems
        return components.url
    }

    static func searchQueriesURL(
        languageRanges: [String],
        query: String?,
        isTrending: Bool
    ) -> URL? {
        var components = baseURLComponents
        components.path = "/v1/search-queries"
        var queryItems = languageRanges.map {
            URLQueryItem(name: "language_ranges[]", value: $0)
        }
        if let query, !isTrending {
            queryItems.append(URLQueryItem(name: "query", value: query))
        }
        if isTrending {
            queryItems.append(URLQueryItem(name: "trending", value: "true"))
        }
        components.queryItems = queryItems
        return components.url
    }

    public static func versionsURL(languageRanges: [String] = [], fields: [String] = [], pageSize: Int? = 99, pageToken: String? = nil) -> URL? {
        var components = baseURLComponents
        components.path = "/v1/bibles"

        let val = languageRanges.isEmpty ? "*" : languageRanges.joined(separator: ",")
        var queryItems = [
            URLQueryItem(name: "language_ranges[]", value: val),
            URLQueryItem(name: "page_size", value: pageSize == nil ? "*" : String(pageSize!))
        ]
        for field in fields {
            queryItems.append(URLQueryItem(name: "fields[]", value: field))
        }
        if let pageToken {
            queryItems.append(URLQueryItem(name: "page_token", value: pageToken))
        }
        components.queryItems = queryItems
        return components.url
    }

    public static var highlightsURL: URL? {
        var components = baseURLComponents
        components.path = "/v1/highlights"
        return components.url
    }

    /// Returns a URL for getting highlights (GET) with query parameters, and create/update with POST
    public static func highlightsURL(bibleId: Int, passageId: String) -> URL? {
        var components = baseURLComponents
        components.path = "/v1/highlights"
        components.queryItems = [
            URLQueryItem(name: "bible_id", value: String(bibleId)),
            URLQueryItem(name: "passage_id", value: passageId)
        ]
        return components.url
    }

    public static func highlightsDeleteURL(bibleId: Int, passageId: String) -> URL? {
        var components = baseURLComponents
        components.path = "/v1/highlights/\(passageId)"
        components.queryItems = [
            URLQueryItem(name: "bible_id", value: String(bibleId))
        ]
        return components.url
    }

    public static func languagesURL(country: String?, fields: [String] = [], pageSize: Int? = 99, pageToken: String? = nil) -> URL? {
        var components = baseURLComponents
        components.path = "/v1/languages"

        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "page_size", value: pageSize == nil ? "*" : String(pageSize!)))
        if let country {
            queryItems.append(URLQueryItem(name: "country", value: country))
        }
        for field in fields {
            queryItems.append(URLQueryItem(name: "fields[]", value: field))
        }
        if let pageToken {
            queryItems.append(URLQueryItem(name: "page_token", value: pageToken))
        }
        components.queryItems = queryItems
        return components.url
    }

}
