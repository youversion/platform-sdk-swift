import Foundation
import YouVersionPlatformCore

/// Resolves playback through the Platform Audio Bibles catalog and chapter routes.
@MainActor
package enum BibleAudioSource {
    /// The recordings and opaque IDs from a catalog listing for one Bible version.
    package struct Catalog: Sendable {
        package let versionID: Int
        let recordings: [YouVersionAudioBible]
    }

    /// Fetches the first eligible recording in catalog rank order for a Bible Card.
    static func clip(for reference: BibleReference, session: URLSession = .shared) async throws -> BibleAudioClip? {
        guard reference.verseStart != nil else {
            return nil
        }
        let versionID = reference.versionId
        var nextPageToken: String?
        var usedPageTokens: Set<String> = []
        repeat {
            try Task.checkCancellation()
            let page = try await YouVersionAPI.AudioBibles.recordings(
                bibleID: versionID, pageSize: 99, pageToken: nextPageToken, session: session
            )
            for entry in page.data where entry.hasTimings && entry.bibleIDs.contains(versionID) {
                try Task.checkCancellation()
                guard let recording = try? await recording(for: reference, entry: entry, session: session) else {
                    continue
                }
                if let clip = BibleAudioClip.clip(for: reference, url: recording.url, cues: recording.cues) {
                    return clip
                }
            }
            nextPageToken = page.nextPageToken
            if let nextPageToken, !usedPageTokens.insert(nextPageToken).inserted {
                throw YouVersionAPIError.invalidResponse
            }
        } while nextPageToken != nil

        try Task.checkCancellation()
        return nil
    }

    /// Lists recordings in server rank order and preserves the IDs from this listing.
    package static func catalog(for versionID: Int, session: URLSession = .shared) async throws -> Catalog {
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

    /// Resolves playable chapters concurrently, keeping their original catalog order for the Reader.
    package static func recordings(
        for reference: BibleReference, catalog: Catalog, session: URLSession = .shared
    ) async throws -> [BibleAudioRecording] {
        guard catalog.versionID == reference.versionId else {
            throw CancellationError()
        }
        let results = await withTaskGroup(of: (Int, BibleAudioRecording?).self) { group in
            for (index, entry) in catalog.recordings.enumerated() where reference.verseStart == nil || entry.hasTimings {
                group.addTask {
                    (index, try? await recording(for: reference, entry: entry, session: session))
                }
            }
            var recordings = [BibleAudioRecording?](repeating: nil, count: catalog.recordings.count)
            for await (index, recording) in group {
                recordings[index] = recording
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
                guard timing.startMilliseconds >= 0 && timing.endMilliseconds > timing.startMilliseconds &&
                      timing.endMilliseconds <= chapter.durationMilliseconds else {
                    return nil
                }
                return BibleAudioClip.Cue(
                    passageID: timing.passageID,
                    startSeconds: Double(timing.startMilliseconds) / 1000,
                    endSeconds: Double(timing.endMilliseconds) / 1000
                )
            },
            untimedChapterDuration: timings.isEmpty ? Double(chapter.durationMilliseconds) / 1000 : nil
        )
    }
}
