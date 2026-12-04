import Foundation
import YouVersionPlatformCore

/// The portion of a recording that narrates the passage displayed by a card.
package struct BibleAudioClip: Equatable, Sendable {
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
    static func resolve(reference: BibleReference, url: URL, cues: [Cue]) -> BibleAudioClip? {
        guard let firstVerse = reference.verseStart else {
            return nil
        }

        let lastVerse = reference.verseEnd ?? firstVerse
        guard firstVerse > 0 && lastVerse >= firstVerse else {
            return nil
        }
        func makeClip(startSeconds: TimeInterval, endSeconds: TimeInterval) -> BibleAudioClip {
            BibleAudioClip(url: url, startSeconds: firstVerse == 1 ? 0 : startSeconds, endSeconds: endSeconds)
        }

        let requestedVerses = firstVerse...lastVerse
        let chapterPrefix = reference.chapterPassageId + "."
        let timedVerses = cues.compactMap { cue -> (verses: ClosedRange<Int>, cue: Cue)? in
            guard cue.startSeconds.isFinite,
                  cue.endSeconds.isFinite,
                  cue.startSeconds >= 0,
                  cue.endSeconds > cue.startSeconds,
                  let verses = cue.verses(chapterPrefix: chapterPrefix),
                  requestedVerses.contains(verses.lowerBound),
                  requestedVerses.contains(verses.upperBound)
            else {
                return nil
            }
            return (verses, cue)
        }
        if let match = timedVerses.first(where: { $0.verses == requestedVerses }) {
            return makeClip(startSeconds: match.cue.startSeconds, endSeconds: match.cue.endSeconds)
        }

        var nextVerse = firstVerse
        var startSeconds: TimeInterval?
        var latestCueStart: TimeInterval = 0
        var endSeconds: TimeInterval = 0
        for (verses, cue) in timedVerses.sorted(by: { $0.verses.lowerBound < $1.verses.lowerBound }) {
            guard verses.lowerBound == nextVerse, cue.startSeconds >= latestCueStart, cue.endSeconds > endSeconds else {
                continue
            }
            startSeconds = startSeconds ?? cue.startSeconds
            latestCueStart = cue.startSeconds
            endSeconds = cue.endSeconds
            if verses.upperBound == lastVerse, let startSeconds {
                return makeClip(startSeconds: startSeconds, endSeconds: endSeconds)
            }
            nextVerse = verses.upperBound + 1
        }
        return nil
    }
}

extension BibleAudioClip.Cue {
    func verses(chapterPrefix: String) -> ClosedRange<Int>? {
        guard passageID.hasPrefix(chapterPrefix) else {
            return nil
        }
        let parts = passageID.split(omittingEmptySubsequences: false) { $0 == "-" || $0 == "+" }
        let verses = parts.compactMap { part -> Int? in
            let verse = part.hasPrefix(chapterPrefix) ? part.dropFirst(chapterPrefix.count) : part
            return Int(verse)
        }
        guard parts.count == verses.count, let first = verses.first, let last = verses.last, first > 0, first <= last else {
            return nil
        }
        if passageID.contains("+") {
            guard !passageID.contains("-"), last - first == verses.count - 1,
                  zip(verses, first...last).allSatisfy({ $0 == $1 }) else {
                return nil
            }
        } else if verses.count > 2 {
            return nil
        }
        return first...last
    }
}
