import Foundation

/// Video metadata and entitled playback sources returned by the Videos API.
public struct YouVersionVideo: Codable, Equatable, Sendable {
    /// The ID issued for this response. Use the latest returned ID for subsequent requests; it is not a stable identity.
    public let id: String
    public let organizationID: String?
    public let title: String?
    public let description: String?
    public let passageIDs: [String]?
    public let languageTag: String?
    public let runtime: Int?
    public let orientation: String?
    public internal(set) var thumbnail: Thumbnail?
    public let playbackSources: [PlaybackSource]
    public let playbackPreviewSources: [PlaybackSource]
    public let shareURL: URL?

    /// A thumbnail URL and the source image’s native dimensions.
    public struct Thumbnail: Codable, Equatable, Sendable {
        public internal(set) var url: URL?
        public let width: Int?
        public let height: Int?

        public var aspectRatio: Double? {
            guard let width, let height, width > 0 && height > 0 else {
                return nil
            }
            return Double(width) / Double(height)
        }
    }

    /// A full-length or preview stream, with its server-provided format such as `hls`, `webm`, `mp4`, or `mp3`.
    public struct PlaybackSource: Codable, Equatable, Sendable {
        public let url: URL
        public let format: String
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, description, runtime, orientation, thumbnail
        case organizationID = "organization_id"
        case passageIDs = "passage_ids"
        case languageTag = "language_tag"
        case playbackSources = "playback_sources"
        case playbackPreviewSources = "playback_preview_sources"
        case shareURL = "share_url"
    }
}
