import Foundation

/// A tag applies to one verse or contiguous verse range per passage.
struct TagPassage: Codable {
    let reference: BibleReference

    /// Validates a verse or contiguous range before sending it to the Tags API.
    init(_ reference: BibleReference) throws {
        guard reference.isValidCompactPassage() else {
            throw YouVersionAPIRequestError(code: .invalidParameter)
        }
        self.reference = reference
    }

    /// Rejects chapter-only and disjoint passage identifiers.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let bibleID = try container.decode(Int.self, forKey: .bibleID)
        let passageID = try container.decode(String.self, forKey: .passageID)
        guard let reference = strictVerseReference(passageID, bibleID: bibleID), reference.isValidCompactPassage() else {
            throw DecodingError.dataCorruptedError(forKey: .passageID, in: container, debugDescription: "Invalid tag passage")
        }
        self.reference = reference
    }

    var passageID: String { reference.compactPassageID }
    var bibleID: Int { reference.versionId }

    /// Encodes the version and passage as a pair.
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(bibleID, forKey: .bibleID)
        try container.encode(passageID, forKey: .passageID)
    }

    private enum CodingKeys: String, CodingKey {
        case bibleID = "bible_id"
        case passageID = "passage_id"
    }
}
