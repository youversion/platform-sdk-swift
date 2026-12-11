import Foundation
import YouVersionPlatformCore

/// Playback metadata for one narrator's chapter recording.
package struct BibleAudioRecording: Sendable {
    package let id: String
    package let title: String
    package let copyright: String?
    let isDramatized: Bool
    let url: URL
    let cues: [BibleAudioClip.Cue]
    let untimedChapterDuration: TimeInterval?

    package struct Passage: Identifiable {
        package let id: String
        package let title: String
        package let copyright: String?
        package let isDramatized: Bool
        package let clip: BibleAudioClip
        package let verses: [Verse]

        /// Returns the active cue. Preambles, gaps and the exact end have no timed verse.
        package func verse(at seconds: TimeInterval) -> Verse? {
            verses.last { $0.startSeconds <= seconds && seconds < $0.endSeconds }
        }

        /// Shows the first verse during the preamble and holds each verse until the next begins.
        package func displayedVerse(at seconds: TimeInterval) -> Verse? {
            verses.last { $0.startSeconds <= seconds } ?? verses.first
        }

        /// In a cue gap, returns the nearest cue in the requested direction.
        /// During the preamble, the first verse is already displayed, so Next skips its cue.
        package func adjacentVerse(to seconds: TimeInterval, isNext: Bool) -> Verse? {
            if isNext {
                let anchor = max(seconds, verses.first?.startSeconds ?? seconds)
                return verses.first { $0.startSeconds > anchor }
            }
            let anchor = verse(at: seconds)?.startSeconds ?? seconds
            return verses.last { $0.startSeconds < anchor }
        }
    }

    package struct Verse: Equatable {
        package let textReferences: [BibleReference]
        package let startSeconds: TimeInterval
        package let endSeconds: TimeInterval

        /// Indicates whether any text reference in this cue contains the verse.
        package func contains(_ verse: Int) -> Bool {
            textReferences.contains { reference in
                guard let first = reference.verseStart, let last = reference.verseEnd else {
                    return false
                }
                return (first...last).contains(verse)
            }
        }
    }

    /// Resolves exact verse coverage or a whole chapter from a recording without timings.
    package func passage(for reference: BibleReference, verseNumbers: Set<Int>) -> Passage? {
        if reference.verseStart == nil, let untimedChapterDuration {
            let clip = BibleAudioClip(url: url, startSeconds: 0, endSeconds: untimedChapterDuration)
            return Passage(id: id, title: title, copyright: copyright, isDramatized: isDramatized, clip: clip, verses: [])
        }
        guard let resolved = Self.timedPassage(for: reference, url: url, cues: cues, verseNumbers: IndexSet(verseNumbers)) else {
            return nil
        }
        return Passage(
            id: id, title: title, copyright: copyright, isDramatized: isDramatized, clip: resolved.clip, verses: resolved.verses
        )
    }

    /// Matches the exact indexed verse set, including discontinuous compound cues.
    /// Starts at asset offset zero for verse 1 to match the YouVersion Bible app.
    static func timedPassage(
        for reference: BibleReference, url: URL, cues: [BibleAudioClip.Cue], verseNumbers: IndexSet,
        prefersSingleCue: Bool = false
    ) -> (clip: BibleAudioClip, verses: [Verse])? {
        let prefix = reference.chapterPassageId + "."
        let eligibleCues = cues.compactMap { cue -> TimedCue? in
            guard cue.startSeconds.isFinite && cue.endSeconds.isFinite &&
                  cue.startSeconds >= 0 && cue.endSeconds > cue.startSeconds,
                  let numbers = cue.verseNumbers(chapterPrefix: prefix),
                  numbers.isSubset(of: verseNumbers) else {
                return nil
            }
            return TimedCue(numbers: numbers, startSeconds: cue.startSeconds, endSeconds: cue.endSeconds)
        }.sorted { $0.startSeconds < $1.startSeconds }

        let path: [TimedCue]?
        if prefersSingleCue, let match = eligibleCues.first(where: { $0.numbers == verseNumbers }) {
            path = [match]
        } else {
            path = completePath(in: eligibleCues, covering: verseNumbers)
        }
        guard let path, let firstCue = path.first, let lastCue = path.last else {
            return nil
        }
        let clip = BibleAudioClip(
            url: url,
            startSeconds: verseNumbers.first == 1 ? 0 : firstCue.startSeconds,
            endSeconds: lastCue.endSeconds
        )
        let verses = path.map { cue in
            Verse(
                textReferences: cue.numbers.rangeView.map { range in
                    BibleReference(
                        versionId: reference.versionId, bookId: reference.bookId, chapter: reference.chapter,
                        verseStart: range.lowerBound, verseEnd: range.upperBound - 1
                    )
                },
                startSeconds: cue.startSeconds,
                endSeconds: cue.endSeconds
            )
        }
        return (clip, verses)
    }

    private static func completePath(in cues: [TimedCue], covering requested: IndexSet) -> [TimedCue]? {
        let cuesByVerse = Dictionary(grouping: cues.indices, by: { cues[$0].numbers.first })
        var deadEnds: Set<SearchStep> = []

        func path(covering remaining: IndexSet, after previous: Int?) -> [TimedCue]? {
            guard let first = remaining.first else {
                return []
            }
            let step = SearchStep(remaining: remaining, previous: previous)
            guard !deadEnds.contains(step) else {
                return nil
            }
            for index in cuesByVerse[first] ?? [] {
                let cue = cues[index]
                guard cue.numbers.isSubset(of: remaining) else {
                    continue
                }
                if let previous,
                   cue.startSeconds < cues[previous].startSeconds || cue.endSeconds <= cues[previous].endSeconds {
                    continue
                }
                if let tail = path(covering: remaining.subtracting(cue.numbers), after: index) {
                    return [cue] + tail
                }
            }
            deadEnds.insert(step)
            return nil
        }

        return path(covering: requested, after: nil)
    }

    private struct TimedCue {
        let numbers: IndexSet
        let startSeconds: TimeInterval
        let endSeconds: TimeInterval
    }

    private struct SearchStep: Hashable {
        let remaining: IndexSet
        let previous: Int?
    }
}
