import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct LanguageOverview: Codable, Sendable, Equatable {
    public let id: String?
    public let language: String?
    public let script: String?
    public let scriptName: String?
    public let aliases: [String]?
    public let displayNames: [String: String?]?
    public let scripts: [String]?
    public let variants: [String]?
    public let countries: [String]?
    public let textDirection: String?
    public let defaultBibleId: Int?

    enum CodingKeys: String, CodingKey {
        case id
        case language
        case script
        case scriptName = "script_name"
        case aliases
        case displayNames = "display_names"
        case scripts
        case variants
        case countries
        case textDirection = "text_direction"
        case defaultBibleId = "default_bible_id"
    }

    public init(id: String? = nil, language: String? = nil, script: String? = nil, scriptName: String? = nil, aliases: [String]? = nil, displayNames: [String: String]? = nil, scripts: [String]? = nil, variants: [String]? = nil, countries: [String]? = nil, textDirection: String = "ltr", defaultBibleId: Int? = nil) {
        self.id = id
        self.language = language
        self.script = script
        self.scriptName = scriptName
        self.aliases = aliases
        self.displayNames = displayNames
        self.scripts = scripts
        self.variants = variants
        self.countries = countries
        self.textDirection = textDirection
        self.defaultBibleId = defaultBibleId
    }

    public static func == (lhs: LanguageOverview, rhs: LanguageOverview) -> Bool {
        lhs.id == rhs.id
    }
}

public extension YouVersionAPI {
    enum Languages {

        /// Retrieves a list of languages supported in the Platform.
        ///
        /// This function fetches language overviews from the YouVersion Platform API.
        /// A valid `YouVersionPlatformConfiguration.appKey` must be set for the request to succeed.
        ///
        /// - Parameters:
        ///   - country: An optional country code for filtering languages. If provided, only languages
        ///     used in that country will be returned.
        ///   - fields: The fields to include in each language overview.
        ///   - accessToken: An optional access token. Defaults to the configured access token.
        ///   - session: The URLSession used to perform the request. Defaults to `URLSession.shared`.
        /// - Returns: An array of LanguageOverview objects.
        public static func languages(country: String? = nil, fields: [String] = [], accessToken providedToken: String? = nil, session: URLSession = .shared) async throws -> [LanguageOverview] {
            try await languages(
                country: country,
                preferredLanguage: nil,
                fields: fields,
                accessToken: providedToken,
                session: session
            )
        }

        /// Retrieves a list of languages supported in the Platform.
        ///
        /// This function fetches language overviews from the YouVersion Platform API.
        /// A valid `YouVersionPlatformConfiguration.appKey` must be set for the request to succeed.
        ///
        /// - Parameters:
        ///   - country: An optional country code for filtering languages. If provided, only languages
        ///     used in that country will be returned.
        ///   - preferredLanguage: An optional language code for localizing the response.
        ///   - fields: The fields to include in each language overview.
        ///   - accessToken: An optional access token. Defaults to the configured access token.
        ///   - session: The URLSession used to perform the request. Defaults to `URLSession.shared`.
        /// - Returns: An array of LanguageOverview objects.
        public static func languages(country: String? = nil, preferredLanguage: String? = nil, fields: [String] = [], accessToken providedToken: String? = nil, session: URLSession = .shared) async throws -> [LanguageOverview] {
            let accessToken = providedToken ?? YouVersionPlatformConfiguration.accessToken

            var allResults: [LanguageOverview] = []
            var pagination = Pagination()

            repeat {
                guard let url = URLBuilder.languagesURL(
                    country: country,
                    fields: fields,
                    pageSize: (1...3).contains(fields.count) ? nil : 99,
                    pageToken: pagination.pageToken
                )
                else {
                    throw URLError(.badURL)
                }

                guard let data = try await YouVersionAPI.dataIfPresent(
                    at: url, accessToken: accessToken, session: session,
                    headers: preferredLanguage.map { ["Accept-Language": $0] } ?? [:]
                ) else {
                    break
                }
                let page = try JSONDecoder().decode(LanguagesResponse.self, from: data)
                allResults.append(contentsOf: page.data)
                try pagination.advance(to: page.nextPageToken)
            } while pagination.pageToken != nil

            return allResults
        }

        private struct LanguagesResponse: Decodable {
            let data: [LanguageOverview]
            let nextPageToken: String?
            let totalSize: Int?

            enum CodingKeys: String, CodingKey {
                case data
                case nextPageToken = "next_page_token"
                case totalSize = "total_size"
            }
        }
    }
}
