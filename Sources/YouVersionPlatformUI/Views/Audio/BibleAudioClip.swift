import Foundation
import YouVersionPlatformCore

/// The portion of a recording that narrates the passage displayed by a card.
package struct BibleAudioClip: Equatable, Sendable {
    /// Allows rounding differences between cue, chapter and media durations.
    static let durationToleranceMilliseconds = 50

    package let url: URL
    package let startSeconds: TimeInterval
    package let endSeconds: TimeInterval

    /// Creates bounded playback for a resolved recording.
    package init(url: URL, startSeconds: TimeInterval, endSeconds: TimeInterval) {
        self.url = url
        self.startSeconds = startSeconds
        self.endSeconds = endSeconds
    }

    /// The playback length, measured in seconds.
    package var duration: TimeInterval { endSeconds - startSeconds }

    struct Cue: Equatable, Sendable {
        let passageID: String
        let startSeconds: TimeInterval
        let endSeconds: TimeInterval
    }

    /// Finds a clip only when the recording has timings for the entire requested verse range.
    /// Starts at zero for verse 1 to match the main YouVersion Bible app.
    static func clip(for reference: BibleReference, url: URL, cues: [Cue]) -> BibleAudioClip? {
        guard let firstVerse = reference.verseStart else {
            return nil
        }

        let lastVerse = reference.verseEnd ?? firstVerse
        guard firstVerse > 0 && lastVerse >= firstVerse else {
            return nil
        }
        guard lastVerse < Int.max else {
            return nil
        }
        return BibleAudioRecording.timedPassage(
            for: reference, url: url, cues: cues, verseNumbers: IndexSet(integersIn: firstVerse...lastVerse),
            prefersSingleCue: true
        )?.clip
    }
}

extension BibleAudioClip.Cue {
    /// Returns the verse numbers explicitly covered by this cue in the requested chapter.
    func verseNumbers(chapterPrefix: String) -> IndexSet? {
        guard passageID.hasPrefix(chapterPrefix) else {
            return nil
        }
        let parts = passageID.split(omittingEmptySubsequences: false) { $0 == "-" || $0 == "+" }
        let verses = parts.compactMap { part -> Int? in
            let verse = part.hasPrefix(chapterPrefix) ? part.dropFirst(chapterPrefix.count) : part
            return Int(verse)
        }
        guard parts.count == verses.count, let first = verses.first, let last = verses.last,
              first > 0 && first <= last && last < Int.max else {
            return nil
        }
        if passageID.contains("+") {
            guard !passageID.contains("-") && zip(verses, verses.dropFirst()).allSatisfy({ $0 < $1 }) else {
                return nil
            }
            return IndexSet(verses)
        }
        guard verses.count <= 2 else {
            return nil
        }
        return IndexSet(integersIn: first...last)
    }
}
