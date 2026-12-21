import Foundation
import YouVersionPlatformCore

/// Resolves playback through the Platform Audio Bibles catalog and chapter routes.
@MainActor
package enum BibleAudioSource {
    /// The recordings and opaque IDs from a catalog listing for one Bible version.
    package struct Catalog: Sendable {
        package let versionID: Int
        package let recordings: [YouVersionAudioBible]
    }

    /// Supplies individual recordings while the source handles selection and concurrent loading.
    package struct Provider: Sendable {
        package let loadCatalog: @MainActor @Sendable (Int) async throws -> Catalog
        let loadRecording: @MainActor @Sendable (BibleReference, YouVersionAudioBible) async throws -> BibleAudioRecording?

        /// Uses the same session for the catalog and its chapter requests.
        package static func live(session: URLSession = .shared) -> Provider {
            Provider(
                loadCatalog: { try await catalog(for: $0, session: session) },
                loadRecording: { try await recording(for: $0, entry: $1, session: session) }
            )
        }
    }

    /// Fetches the first playable recording in catalog or host preference order.
    static func clip(
        for reference: BibleReference,
        selection: YouVersionAudioBibleSelection? = nil,
        session: URLSession = .shared
    ) async throws -> BibleAudioClip? {
        guard reference.verseStart != nil else {
            return nil
        }
        let versionID = reference.versionId
        var nextPageToken: String?
        var usedPageTokens: Set<String> = []
        var catalog: [YouVersionAudioBible] = []
        repeat {
            try Task.checkCancellation()
            let page = try await YouVersionAPI.AudioBibles.recordings(
                bibleID: versionID, pageSize: 99, pageToken: nextPageToken, session: session
            )
            let entries = page.data.filter { $0.bibleIDs.contains(versionID) }
            if selection == nil {
                if let clip = try await playableClip(for: reference, in: entries, session: session) {
                    return clip
                }
            } else {
                catalog += entries
            }
            nextPageToken = page.nextPageToken
            if let nextPageToken, !usedPageTokens.insert(nextPageToken).inserted {
                throw YouVersionAPIError.invalidResponse
            }
        } while nextPageToken != nil

        try Task.checkCancellation()
        guard let selection else {
            return nil
        }
        let entries = selectedEntries(for: reference, in: catalog, using: selection)
        return try await playableClip(for: reference, in: entries, session: session)
    }

    private static func selectedEntries(
        for reference: BibleReference, in entries: [YouVersionAudioBible], using selection: YouVersionAudioBibleSelection
    ) -> [YouVersionAudioBible] {
        let requestedOrder = selection(reference, entries)
        var entriesByID = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return requestedOrder.compactMap { entriesByID.removeValue(forKey: $0.id) }
    }

    private static func playableClip(
        for reference: BibleReference, in entries: [YouVersionAudioBible], session: URLSession
    ) async throws -> BibleAudioClip? {
        for entry in entries where entry.hasTimings {
            try Task.checkCancellation()
            let recording = try? await recording(for: reference, entry: entry, session: session)
            try Task.checkCancellation()
            if let recording, let clip = BibleAudioClip.clip(for: reference, url: recording.url, cues: recording.cues) {
                return clip
            }
        }
        return nil
    }

    /// Lists recordings in server rank order and preserves the IDs from this listing.
    private static func catalog(for versionID: Int, session: URLSession = .shared) async throws -> Catalog {
        var entries: [YouVersionAudioBible] = []
        var nextPageToken: String?
        var usedPageTokens: Set<String> = []
        repeat {
            try Task.checkCancellation()
            let page = try await YouVersionAPI.AudioBibles.recordings(
                bibleID: versionID, pageSize: 99, pageToken: nextPageToken, session: session
            )
            entries += page.data.filter { $0.bibleIDs.contains(versionID) }
            nextPageToken = page.nextPageToken
            if let nextPageToken, !usedPageTokens.insert(nextPageToken).inserted {
                throw YouVersionAPIError.invalidResponse
            }
        } while nextPageToken != nil

        return Catalog(versionID: versionID, recordings: entries)
    }

    /// Resolves recordings concurrently and offers eligible playback candidates in priority order.
    package static func recordings(
        for reference: BibleReference,
        catalog: Catalog,
        selection: YouVersionAudioBibleSelection? = nil,
        provider: Provider,
        preferredRecordingID: String? = nil,
        onCandidate: ((BibleAudioRecording) -> Bool)? = nil
    ) async throws -> [BibleAudioRecording] {
        guard catalog.versionID == reference.versionId else {
            throw CancellationError()
        }
        try Task.checkCancellation()
        let selected = selection.map { selectedEntries(for: reference, in: catalog.recordings, using: $0) }
            ?? catalog.recordings
        let entries = selected.filter { reference.verseStart == nil || $0.hasTimings }
        let priority = entries.indices.sorted { first, second in
            entries[first].id == preferredRecordingID && entries[second].id != preferredRecordingID
        }
        let results = await withTaskGroup(of: (Int, BibleAudioRecording?).self) { group in
            for (index, entry) in entries.enumerated() {
                group.addTask {
                    (index, try? await provider.loadRecording(reference, entry))
                }
            }
            var recordings = [BibleAudioRecording?](repeating: nil, count: entries.count)
            var completed: Set<Int> = []
            var candidates = priority[...]
            for await (index, recording) in group {
                recordings[index] = recording
                if let onCandidate, !candidates.isEmpty && !Task.isCancelled {
                    completed.insert(index)
                    while let first = candidates.first, completed.contains(first) {
                        candidates.removeFirst()
                        if let recording = recordings[first], onCandidate(recording) {
                            candidates = []
                        }
                    }
                }
            }
            return recordings.compactMap { $0 }
        }
        try Task.checkCancellation()
        return results
    }

    private static func recording(
        for reference: BibleReference, entry: YouVersionAudioBible, session: URLSession
    ) async throws -> BibleAudioRecording? {
        guard let chapter = try await YouVersionAPI.AudioBibles.chapter(
            audioBibleID: entry.id, bookID: reference.bookId, chapterID: String(reference.chapter), session: session
        ),
           chapter.passageID == reference.chapterPassageId && chapter.durationMilliseconds > 0 else {
            return nil
        }
        let sources = chapter.playbackSources.filter { $0.url.scheme?.lowercased() == "https" && $0.url.host != nil }
        guard let source = sources.first(where: { $0.format == "mp3" }) ?? sources.first(where: { $0.format == "hls" }) else {
            return nil
        }

        let timings = chapter.timings ?? []
        return BibleAudioRecording(
            id: entry.id,
            title: entry.title,
            copyright: entry.copyright,
            isDramatized: entry.isDramatized,
            url: source.url,
            cues: timings.compactMap { timing in
                let endMilliseconds = min(timing.endMilliseconds, chapter.durationMilliseconds)
                guard timing.startMilliseconds >= 0 && endMilliseconds > timing.startMilliseconds &&
                      timing.endMilliseconds - endMilliseconds <= BibleAudioClip.durationToleranceMilliseconds else {
                    return nil
                }
                return BibleAudioClip.Cue(
                    passageID: timing.passageID,
                    startSeconds: Double(timing.startMilliseconds) / 1000,
                    endSeconds: Double(endMilliseconds) / 1000
                )
            },
            untimedChapterDuration: timings.isEmpty ? Double(chapter.durationMilliseconds) / 1000 : nil
        )
    }
}
