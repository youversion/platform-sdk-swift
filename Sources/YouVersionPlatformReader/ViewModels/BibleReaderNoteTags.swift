import Foundation
import Observation
import YouVersionPlatformCore

/// Suggestions belong to one open composer. Selecting a label only edits the note.
@MainActor
@Observable
final class BibleReaderNoteTags {
    private var labels: [String] = []
    private var loadingID: UUID?
    private(set) var hasLoadFailed = false

    var isLoading: Bool { loadingID != nil }

    /// Passage tags can contain commas, but the Notes API excludes them.
    static func isValidLabel(_ label: String) -> Bool {
        !label.contains(",") && !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Keeps the server's order and includes labels found only on notes.
    func suggestions(for draft: BibleReaderNoteDraft, selectedFirst: Bool = false) -> [String] {
        guard !draft.isInvalidated else {
            return []
        }
        var seen = Set<String>()
        let available = labels + draft.savedNotes.flatMap { $0.tags ?? [] }.filter(Self.isValidLabel)
        return (selectedFirst ? draft.tags + available : available + draft.tags)
            .filter { seen.insert($0).inserted }
    }

    /// Loads all pages while the same account still has access.
    func load(
        for draft: BibleReaderNoteDraft,
        hasAccess: () -> Bool = { YouVersionAPI.hasPermission(YouVersionAPI.Users.readTagsPermission) },
        fetch: (String?) async throws -> YouVersionTagCollection = { token in
            try await YouVersionAPI.Tags.tags(pageSize: 99, pageToken: token)
        }
    ) async {
        let requestID = UUID()
        loadingID = requestID
        defer {
            if loadingID == requestID { loadingID = nil }
        }
        hasLoadFailed = false
        labels = []
        var token: String?
        var visitedTokens = Set<String>()
        guard !Task.isCancelled && draft.validateAccount() && hasAccess() else {
            return
        }
        do {
            repeat {
                let page = try await fetch(token)
                guard loadingID == requestID else {
                    return
                }
                guard !Task.isCancelled && draft.validateAccount() && hasAccess() else {
                    labels = []
                    return
                }
                labels += page.tags.map(\.label).filter(Self.isValidLabel)
                token = page.nextPageToken
                if let token, !visitedTokens.insert(token).inserted {
                    throw URLError(.badServerResponse)
                }
            } while token != nil
        } catch {
            guard loadingID == requestID else {
                return
            }
            guard !Task.isCancelled && draft.validateAccount() && hasAccess() else {
                labels = []
                return
            }
            switch error {
            case YouVersionAPIError.notPermitted, YouVersionAPIError.missingAuthentication:
                labels = []
            default:
                break
            }
            hasLoadFailed = true
        }
    }
}
