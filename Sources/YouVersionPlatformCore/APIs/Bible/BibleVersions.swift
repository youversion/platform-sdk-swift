import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public extension YouVersionAPI.Bible {
    /// Retrieves a list of Bible versions available for a specified language tag.
    ///
    /// This function fetches Bible version overviews for the provided BCP 47 language tag (e.g., "en").
    /// A valid `YouVersionPlatformConfiguration.appKey` must be set for the request to succeed.
    ///
    /// - Parameters:
    ///   - languageTag: An optional language tag per BCP 47 for filtering available Bible versions. If `nil`
    ///     the function returns versions for all languages.
    ///   - session: The URLSession used to perform the request. Defaults to `URLSession.shared`.
    /// - Returns: An array of ``BibleVersion`` objects representing the available Bible versions for the language.
    ///
    /// - Throws:
    ///   - `URLError` if the URL is invalid.
    ///   - `YouVersionAPIError.notPermitted` if the app key is invalid or lacks permission.
    ///   - `YouVersionAPIError.cannotDownload` if the server returns an unexpected status.
    ///   - `YouVersionAPIError.invalidResponse` if the server response is not valid.
    static func versions(forLanguageTag languageTag: String? = nil, accessToken providedToken: String? = nil, session: URLSession = .shared) async throws -> [BibleVersion] {
        let accessToken = providedToken ?? YouVersionPlatformConfiguration.accessToken
        let range = languageTag == nil ? [] : [languageTag!]

        var allResults: [BibleVersion] = []
        var pagination = Pagination()

        repeat {
            guard let url = URLBuilder.versionsURL(languageRanges: range, pageSize: 99, pageToken: pagination.pageToken) else {
                throw URLError(.badURL)
            }

            guard let data = try await YouVersionAPI.dataIfPresent(at: url, accessToken: accessToken, session: session) else {
                break
            }
            let page = try JSONDecoder().decode(BibleVersionsResponse.self, from: data)
            allResults.append(contentsOf: page.data)
            try pagination.advance(to: page.nextPageToken)
        } while pagination.pageToken != nil

        return allResults
    }

    struct BibleVersionMinimalInfo: Equatable, Sendable {
        public let id: Int
        public let languageTag: String?  // see BCP 47
    }

    static func permittedVersions(
        forLanguageTag languageTag: String? = nil,
        accessToken providedToken: String? = nil,
        session: URLSession = .shared
    ) async throws -> [BibleVersionMinimalInfo] {
        let accessToken = providedToken ?? YouVersionPlatformConfiguration.accessToken
        let range = languageTag == nil ? [] : [languageTag!]

        // pageSize: nil means fetch them all. Permitted since we're only getting two fields.
        guard let url = URLBuilder.versionsURL(languageRanges: range, fields: ["id", "language_tag"], pageSize: nil) else {
            throw URLError(.badURL)
        }
        let data = try await YouVersionAPI.data(at: url, accessToken: accessToken, session: session)
        let responseObject = try JSONDecoder().decode(BibleVersionsResponse.self, from: data)
        return responseObject.data.map({ BibleVersionMinimalInfo(id: $0.id, languageTag: $0.languageTag) })
    }

    private struct BibleVersionsResponse: Decodable {
        let data: [BibleVersion]
        let nextPageToken: String?

        enum CodingKeys: String, CodingKey {
            case data
            case nextPageToken = "next_page_token"
        }
    }
}
