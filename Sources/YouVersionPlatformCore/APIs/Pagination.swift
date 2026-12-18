/// Tracks continuation tokens for one complete collection request.
struct Pagination {
    private var seenTokens: Set<String> = []
    private(set) var pageToken: String?

    /// Empty or absent tokens end the collection. A cycle cannot yield a complete result.
    mutating func advance(to nextToken: String?) throws {
        guard let nextToken, !nextToken.isEmpty else {
            pageToken = nil
            return
        }
        guard seenTokens.insert(nextToken).inserted else {
            throw YouVersionAPIError.invalidResponse
        }
        pageToken = nextToken
    }
}
