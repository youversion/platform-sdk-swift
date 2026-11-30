import Foundation

/// One page of videos accessible to the calling app.
public struct YouVersionVideoCollection: Codable, Equatable, Sendable {
    public let videos: [YouVersionVideo]
    /// Continue while this token is present, even when `videos` is empty.
    public let nextPageToken: String?
    /// An upper bound across all pages; some videos may not match the requested language.
    public let totalSize: Int

    private enum CodingKeys: String, CodingKey {
        case videos = "data"
        case nextPageToken = "next_page_token"
        case totalSize = "total_size"
    }
}
