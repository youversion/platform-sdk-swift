import Foundation
import Observation
import YouVersionPlatformCore

/// Suggestions belong to one open composer. Selecting a label only edits the note.
@MainActor
@Observable
final class BibleReaderNoteTags {
    private(set) var labels: [String] = []
    private(set) var isLoading = false
    private(set) var failed = false

    /// Keeps the server's order and includes labels found only on notes.
    func suggestions(for draft: BibleReaderNoteDraft, selectedFirst: Bool = false) -> [String] {
        guard !draft.isInvalidated else {
            return []
        }
        var seen = Set<String>()
        let available = labels + draft.savedNotes.flatMap { $0.tags ?? [] }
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
        guard !isLoading else {
            return
        }
        isLoading = true
        defer { isLoading = false }
        failed = false
        labels = []
        var token: String?
        var seen = Set<String>()
        do {
            repeat {
                guard !Task.isCancelled, draft.validateAccount(), hasAccess() else {
                    return
                }
                let page = try await fetch(token)
                guard !Task.isCancelled, draft.validateAccount(), hasAccess() else {
                    labels = []
                    return
                }
                labels.append(contentsOf: page.tags.map(\.label))
                token = page.nextPageToken
            } while token.map({ seen.insert($0).inserted }) == true
        } catch {
            failed = !Task.isCancelled && draft.validateAccount() && hasAccess()
        }
    }
}
