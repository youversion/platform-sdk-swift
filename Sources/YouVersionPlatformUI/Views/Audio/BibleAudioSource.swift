import Foundation
import YouVersionPlatformCore

/// Resolves playback through the Platform Audio Bibles catalog and chapter routes.
@MainActor
enum BibleAudioSource {
    /// Fetches the first eligible recording in catalog rank order for a Bible Card.
    static func clip(for reference: BibleReference, session: URLSession = .shared) async throws -> BibleAudioClip? {
        guard reference.verseStart != nil else {
            return nil
        }
        let catalog = try await catalog(for: reference.versionId, session: session)
        for entry in catalog where entry.hasTimings {
            try Task.checkCancellation()
            guard let recording = try? await recording(for: reference, entry: entry, session: session) else {
                continue
            }
            if let clip = BibleAudioClip.clip(for: reference, url: recording.url, cues: recording.cues) {
                return clip
            }
        }
        try Task.checkCancellation()
        return nil
    }

    /// Lists recordings in server rank order and preserves the IDs from this listing.
    private static func catalog(for versionID: Int, session: URLSession) async throws -> [YouVersionAudioBible] {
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

        return entries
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
