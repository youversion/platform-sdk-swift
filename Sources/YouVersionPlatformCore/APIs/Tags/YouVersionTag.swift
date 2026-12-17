import Foundation

/// A label and the passages it applies to across Bible versions.
public struct YouVersionTag: Decodable, Equatable, Identifiable, Sendable {
    /// Tags and notes use the same private and public visibility values.
    public typealias Status = YouVersionNote.Status

    public let label: String
    public let status: Status
    public let references: [BibleReference]

    /// Decodes each passage independently, preserving the order and boundaries returned by the API.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        label = try container.decode(String.self, forKey: .label)
        status = try container.decode(Status.self, forKey: .status)
        references = try container.decode([TagPassage].self, forKey: .passages).map(\.reference)
    }

    /// The unescaped label identifies the tag for the signed-in user.
    public var id: String { label }

    private enum CodingKeys: String, CodingKey {
        case label, status, passages
    }
}

/// One page of tags. Unfiltered requests have no known total.
public struct YouVersionTagCollection: Decodable, Equatable, Sendable {
    public let tags: [YouVersionTag]
    public let totalSize: Int?
    public let nextPageToken: String?

    private enum CodingKeys: String, CodingKey {
        case tags = "data"
        case totalSize = "total_size"
        case nextPageToken = "next_page_token"
    }
}
