import Foundation
import YouVersionPlatformCore

/// Resolves an exact BibleCard clip from chapter timings.
enum BibleAudioRecording {
    /// Matches the exact indexed verse set, including discontinuous compound cues.
    /// Starts at asset offset zero for verse 1 to match the YouVersion Bible app.
    static func timedClip(
        for reference: BibleReference, url: URL, cues: [BibleAudioClip.Cue], verseNumbers: IndexSet
    ) -> BibleAudioClip? {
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
        if let match = eligibleCues.first(where: { $0.numbers == verseNumbers }) {
            path = [match]
        } else {
            path = completePath(in: eligibleCues, covering: verseNumbers)
        }
        guard let path, let firstCue = path.first, let lastCue = path.last else {
            return nil
        }
        return BibleAudioClip(
            url: url,
            startSeconds: verseNumbers.first == 1 ? 0 : firstCue.startSeconds,
            endSeconds: lastCue.endSeconds
        )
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
