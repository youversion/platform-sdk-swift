import Foundation
import Testing
import YouVersionPlatformCore
@testable import YouVersionPlatformUI

struct BibleAudioClipTests {
    private let url = URL(filePath: "/chapter.mp3")

    @Test func coversAnExactRangeStartingAtZero() {
        let timings = [
            cue("GEN.1.3", 4, 7),
            cue("GEN.1.1", 0, 2),
            cue("GEN.1.2", 2, 4),
            cue("GEN.1.4", 7, 10),
        ]
        let clip = BibleAudioClip.resolve(reference: reference(1, 3), url: url, cues: timings)
        #expect(clip == BibleAudioClip(url: url, startSeconds: 0, endSeconds: 7))
    }

    @Test(arguments: [(1, 1, 0.0, 7.08), (1, 2, 0.0, 9.92), (2, 2, 7.08, 9.92)])
    func onlyPassagesStartingAtVerseOneIgnoreTheStartCue(
        firstVerse: Int,
        lastVerse: Int,
        expectedStart: TimeInterval,
        expectedEnd: TimeInterval
    ) {
        let timings = [cue("GEN.1.1", 0.64, 7.08), cue("GEN.1.2", 7.08, 9.92)]
        let clip = BibleAudioClip.resolve(reference: reference(firstVerse, lastVerse), url: url, cues: timings)
        #expect(clip == BibleAudioClip(url: url, startSeconds: expectedStart, endSeconds: expectedEnd))
    }

    @Test func prefersAnExactCombinedCueOverPartialRows() {
        let timings = [cue("GEN.1.1", 0, 2), cue("GEN.1.1-3", 0, 6)]
        let clip = BibleAudioClip.resolve(reference: reference(1, 3), url: url, cues: timings)
        #expect(clip == BibleAudioClip(url: url, startSeconds: 0, endSeconds: 6))
    }

    @Test func acceptsConsecutiveVersesWithOverlappingTimingBoundaries() {
        let timings = [cue("GEN.1.1", 0, 2), cue("GEN.1.2", 1.9, 4)]
        let clip = BibleAudioClip.resolve(reference: reference(1, 2), url: url, cues: timings)
        #expect(clip == BibleAudioClip(url: url, startSeconds: 0, endSeconds: 4))
    }

    @Test(arguments: ["GEN.1.16-17", "GEN.1.16-GEN.1.17", "GEN.1.16+GEN.1.17"])
    func combinedCueRequiresBothVerses(passageID: String) {
        let timings = [cue(passageID, 16, 20)]
        #expect(BibleAudioClip.resolve(reference: reference(16, 17), url: url, cues: timings) != nil)
        #expect(BibleAudioClip.resolve(reference: reference(16, 16), url: url, cues: timings) == nil)
        #expect(BibleAudioClip.resolve(reference: reference(17, 17), url: url, cues: timings) == nil)
    }

    @Test func rejectsMissingCoverageAndNonpositiveTimings() {
        let timings = [cue("GEN.1.1", 0, 2), cue("GEN.1.2", 2, 2), cue("GEN.1.3", 4, 7)]
        #expect(BibleAudioClip.resolve(reference: reference(1, 3), url: url, cues: timings) == nil)
        #expect(BibleAudioClip.resolve(reference: reference(1, 1), url: url, cues: []) == nil)
    }

    @Test(arguments: ["GEN.1.1+GEN.1.3", "GEN.1.1-GEN.2.3", "GEN.2.1-3", "GEN.1.0-3"])
    func rejectsNoncontiguousOrMismatchedReferences(passageID: String) {
        #expect(BibleAudioClip.resolve(reference: reference(1, 3), url: url, cues: [cue(passageID, 0, 7)]) == nil)
    }

    private func reference(_ start: Int, _ end: Int) -> BibleReference {
        BibleReference(versionId: 111, bookId: "GEN", chapter: 1, verseStart: start, verseEnd: end)
    }

    private func cue(_ passageID: String, _ start: TimeInterval, _ end: TimeInterval) -> BibleAudioClip.Cue {
        BibleAudioClip.Cue(passageID: passageID, startSeconds: start, endSeconds: end)
    }
}
