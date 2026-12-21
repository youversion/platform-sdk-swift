import Foundation

/// Metadata for one Audio Bible recording.
public struct YouVersionAudioBible: Codable, Equatable, Sendable {
    /// An opaque ID to use as-is on Audio Bible routes. It can change between catalog responses.
    public let id: String
    /// Durable recording key within this environment. Save it for comparison or filtering.
    /// Use the current `id` for playback and other recording routes.
    public let stableID: String?
    public let title: String
    public let isDramatized: Bool
    /// Whether the recording provides verse timings. Consult each chapter for the timings it contains.
    public let hasTimings: Bool
    public let copyright: String?
    public let organizationID: String?
    public let bibleIDs: [Int]
    public let languageTag: String

    private enum CodingKeys: String, CodingKey {
        case id, title, copyright
        case stableID = "stable_id"
        case isDramatized = "dramatized"
        case hasTimings = "has_timings"
        case organizationID = "organization_id"
        case bibleIDs = "bible_ids"
        case languageTag = "language_tag"
    }
}

/// One page of Audio Bible recordings and its continuation token.
public struct YouVersionAudioBibleCollection: Codable, Equatable, Sendable {
    public let data: [YouVersionAudioBible]
    /// Pass this opaque token to the next request with the same Bible version filter.
    public let nextPageToken: String?
    /// The total across all pages. Nil when the server responds with no content.
    public let totalSize: Int?

    private enum CodingKeys: String, CodingKey {
        case data
        case nextPageToken = "next_page_token"
        case totalSize = "total_size"
    }
}

/// The indexed text structure for an Audio Bible. An indexed chapter may lack audio.
public struct YouVersionAudioBibleIndex: Codable, Sendable {
    public let textDirection: String?
    public let books: [BibleBook]?

    private enum CodingKeys: String, CodingKey {
        case textDirection = "text_direction"
        case books
    }
}

/// A playable chapter of an Audio Bible recording.
public struct YouVersionAudioBibleChapter: Codable, Equatable, Sendable {
    public let id: String
    public let passageID: String
    public let durationMilliseconds: Int
    public let playbackSources: [PlaybackSource]
    /// Timings in playback order, or nil if the recording has no timings for this chapter.
    public let timings: [Timing]?

    private enum CodingKeys: String, CodingKey {
        case id, timings
        case passageID = "passage_id"
        case durationMilliseconds = "duration_ms"
        case playbackSources = "playback_sources"
    }

    /// A seekable playback URL and its format.
    public struct PlaybackSource: Codable, Equatable, Sendable {
        /// Load this URL as given. Playback requests do not require an app key.
        public let url: URL
        /// The server's format identifier, such as `mp3` or `hls`.
        public let format: String
    }

    /// The time span for a verse or a group of verses read together.
    public struct Timing: Codable, Equatable, Sendable {
        public let passageID: String
        public let startMilliseconds: Int
        /// The instant after the last included audio.
        public let endMilliseconds: Int

        private enum CodingKeys: String, CodingKey {
            case passageID = "passage_id"
            case startMilliseconds = "start_ms"
            case endMilliseconds = "end_ms"
        }
    }
}
