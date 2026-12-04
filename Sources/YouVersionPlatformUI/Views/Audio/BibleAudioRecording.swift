import Foundation
import YouVersionPlatformCore

/// Playback metadata for one narrator's chapter recording.
package struct BibleAudioRecording {
    package let id: String
    package let title: String?
    package let publisherName: String?
    let isDramatized: Bool
    let url: URL
    let cues: [BibleAudioClip.Cue]

    package struct Passage: Identifiable {
        package let id: String
        package let title: String?
        package let publisherName: String?
        package let isDramatized: Bool
        package let clip: BibleAudioClip
        package let verses: [Verse]

        /// Returns the active cue. Preambles, gaps and the exact end have no timed verse.
        package func verse(at seconds: TimeInterval) -> Verse? {
            verses.last { $0.startSeconds <= seconds && seconds < $0.endSeconds }
        }

        /// In a cue gap, returns the nearest cue in the requested direction.
        package func adjacentVerse(to seconds: TimeInterval, isNext: Bool) -> Verse? {
            if isNext {
                return verses.first { $0.startSeconds > seconds }
            }
            let anchor = verse(at: seconds)?.startSeconds ?? seconds
            return verses.last { $0.startSeconds < anchor }
        }
    }

    package struct Verse: Equatable {
        package let reference: BibleReference
        package let startSeconds: TimeInterval
        package let endSeconds: TimeInterval
    }

    /// Resolves a bounded passage with timings for every verse present in the displayed text.
    /// Combined cues must fit inside the passage. When it starts at verse 1, start audio
    /// at offset zero to match the YouVersion Bible app and keep the original cues for Lyrics.
    package func passage(for reference: BibleReference, verseNumbers: Set<Int>) -> Passage? {
        guard let first = verseNumbers.min(), let last = verseNumbers.max() else {
            return nil
        }

        let prefix = reference.chapterPassageId + "."
        let eligibleCues = cues.compactMap { cue -> Verse? in
            guard cue.startSeconds.isFinite, cue.endSeconds.isFinite,
                  cue.startSeconds >= 0, cue.endSeconds > cue.startSeconds,
                  let verses = cue.verses(chapterPrefix: prefix),
                  (first...last).contains(verses.lowerBound), (first...last).contains(verses.upperBound),
                  verseNumbers.contains(verses.lowerBound), verseNumbers.contains(verses.upperBound) else {
                return nil
            }
            return Verse(
                reference: BibleReference(
                    versionId: reference.versionId, bookId: reference.bookId, chapter: reference.chapter,
                    verseStart: verses.lowerBound, verseEnd: verses.upperBound
                ),
                startSeconds: cue.startSeconds,
                endSeconds: cue.endSeconds
            )
        }

        let sortedCues = eligibleCues.sorted { $0.startSeconds < $1.startSeconds }
        let cuesByVerse = Dictionary(grouping: sortedCues.indices) { sortedCues[$0].reference.verseStart }
        let orderedVerses = verseNumbers.sorted()
        let nextVerse = Dictionary(uniqueKeysWithValues: zip(orderedVerses, orderedVerses.dropFirst()))
        var deadEnds = Set<Int>()

        func completePath(from index: Int) -> [Verse]? {
            let cue = sortedCues[index]
            guard !deadEnds.contains(index), let endVerse = cue.reference.verseEnd else {
                return nil
            }
            if endVerse == last {
                return [cue]
            }
            if let next = nextVerse[endVerse] {
                for candidate in cuesByVerse[next] ?? [] {
                    let successor = sortedCues[candidate]
                    if successor.startSeconds > cue.startSeconds && successor.endSeconds > cue.endSeconds,
                       let tail = completePath(from: candidate) {
                        return [cue] + tail
                    }
                }
            }
            deadEnds.insert(index)
            return nil
        }

        guard let verses = cuesByVerse[first]?.lazy.compactMap({ completePath(from: $0) }).first,
              let firstCue = verses.first, let lastCue = verses.last else {
            return nil
        }
        let clip = BibleAudioClip(
            url: url,
            startSeconds: first == 1 ? 0 : firstCue.startSeconds,
            endSeconds: lastCue.endSeconds
        )
        return Passage(
            id: id, title: title, publisherName: publisherName, isDramatized: isDramatized, clip: clip, verses: verses
        )
    }
}
