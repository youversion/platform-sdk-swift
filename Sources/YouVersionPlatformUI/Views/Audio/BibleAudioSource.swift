import Foundation
import YouVersionPlatformCore

/// Resolves playback through the Platform Audio Bibles catalog and chapter routes.
@MainActor
enum BibleAudioSource {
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
        guard let requestedOrder = selection?(reference, catalog) else {
            return nil
        }
        var catalogByID = Dictionary(catalog.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let selectedEntries = requestedOrder.compactMap { catalogByID.removeValue(forKey: $0.id) }
        return try await playableClip(for: reference, in: selectedEntries, session: session)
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

    private static func recording(
        for reference: BibleReference, entry: YouVersionAudioBible, session: URLSession
    ) async throws -> (url: URL, cues: [BibleAudioClip.Cue])? {
        guard let chapter = try await YouVersionAPI.AudioBibles.chapter(
            audioBibleID: entry.id, bookID: reference.bookId, chapterID: String(reference.chapter), session: session
        ),
           chapter.passageID == reference.chapterPassageId && chapter.durationMilliseconds > 0,
           let timings = chapter.timings, !timings.isEmpty else {
            return nil
        }
        let sources = chapter.playbackSources.filter { $0.url.scheme?.lowercased() == "https" && $0.url.host != nil }
        guard let source = sources.first(where: { $0.format == "mp3" }) ?? sources.first(where: { $0.format == "hls" }) else {
            return nil
        }

        return (
            url: source.url,
            cues: timings.compactMap { timing in
                guard timing.startMilliseconds >= 0 && timing.endMilliseconds > timing.startMilliseconds &&
                      timing.endMilliseconds <= chapter.durationMilliseconds else {
                    return nil
                }
                return BibleAudioClip.Cue(
                    passageID: timing.passageID,
                    startSeconds: Double(timing.startMilliseconds) / 1000,
                    endSeconds: Double(timing.endMilliseconds) / 1000
                )
            }
        )
    }
}
