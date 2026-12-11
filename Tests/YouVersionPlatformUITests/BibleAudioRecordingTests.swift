import Foundation
import Testing
import YouVersionPlatformCore
@testable import YouVersionPlatformUI

struct BibleAudioRecordingTests {
    private let chapter = BibleReference(versionId: 111, bookId: "JHN", chapter: 1)
    private let url = URL(filePath: "/test.mp3")

    @Test func timedTextUsesActualOffsetsAndCombinedCues() throws {
        let recording = recording(cues: [
            cue("JHN.1.1", from: 2, to: 5),
            cue("JHN.1.2+JHN.1.3", from: 6, to: 10),
            cue("JHN.1.4", from: 10, to: 12)
        ])
        let passage = try #require(recording.passage(for: chapter, verseNumbers: [1, 2, 3, 4]))
        #expect(passage.clip.startSeconds == 0)
        #expect(passage.verse(at: 0) == nil)
        #expect(passage.verse(at: 2)?.textReferences.first?.verseStart == 1)
        #expect(passage.verse(at: 5) == nil)
        #expect(passage.verse(at: 6)?.textReferences.first?.verseStart == 2)
        #expect(passage.verse(at: 6)?.textReferences.first?.verseEnd == 3)
        #expect(passage.verse(at: 10)?.textReferences.first?.verseStart == 4)
        #expect(passage.verse(at: 12) == nil)
        #expect(passage.displayedVerse(at: 0) == passage.verses[0])
        #expect(passage.displayedVerse(at: 1.9) == passage.verses[0])
        #expect(passage.displayedVerse(at: 5.5) == passage.verses[0])
        #expect(passage.displayedVerse(at: 6) == passage.verses[1])
        #expect(passage.displayedVerse(at: 12) == passage.verses[2])
        #expect(passage.adjacentVerse(to: 0, isNext: true) == passage.verses[1])
        #expect(passage.adjacentVerse(to: 1.9, isNext: true) == passage.verses[1])
        #expect(passage.adjacentVerse(to: 0, isNext: false) == nil)
        #expect(passage.adjacentVerse(to: 5.5, isNext: true)?.textReferences.first?.verseStart == 2)
        #expect(passage.adjacentVerse(to: 5.5, isNext: false)?.startSeconds == 2)
        #expect(passage.adjacentVerse(to: 10, isNext: false)?.textReferences.first?.verseStart == 2)
        #expect(passage.adjacentVerse(to: 10, isNext: true) == nil)
    }

    @Test func missingOrInvalidCoverageOnlyAllowsFullyTimedRequestedVerses() throws {
        let recording = recording(cues: [
            cue("JHN.1.1", from: 1, to: 1),
            cue("JHN.1.2", from: 4, to: 7),
            cue("JHN.1.3-4", from: 7, to: 10),
            cue("JHN.2.5", from: 10, to: 13)
        ])
        #expect(recording.passage(for: chapter, verseNumbers: [1, 2, 3, 4, 5]) == nil)
        #expect(recording.passage(for: chapter, verseNumbers: [3]) == nil)
        #expect(recording.passage(for: chapter, verseNumbers: []) == nil)
        let excerpt = try #require(recording.passage(for: chapter, verseNumbers: [2, 3, 4]))
        #expect(excerpt.clip.startSeconds == 4)
        #expect(excerpt.clip.endSeconds == 10)
    }

    @Test func completeCoverageCanSkipAPartialCueWithTheSameStartVerse() throws {
        let recording = recording(cues: [
            cue("JHN.1.1", from: 0, to: 2),
            cue("JHN.1.1-3", from: 0, to: 5),
            cue("JHN.1.4", from: 5, to: 9)
        ])
        let passage = try #require(recording.passage(for: chapter, verseNumbers: [1, 2, 3, 4]))
        #expect(passage.verses.map { $0.textReferences.map(\.verseStart) } == [[1], [4]])
        #expect(passage.verses.map { $0.textReferences.map(\.verseEnd) } == [[3], [4]])
        #expect(passage.clip.endSeconds == 9)
    }

    @Test func discontinuousCueCoversOnlyTheVersesItNames() throws {
        let combined = cue("JHN.1.16+JHN.1.18", from: 10, to: 15)
        let sparseRecording = recording(cues: [combined])
        let passage = try #require(sparseRecording.passage(for: chapter, verseNumbers: [16, 18]))
        let verse = try #require(passage.verse(at: 12))
        #expect(verse.textReferences.compactMap(\.verseStart) == [16, 18])
        #expect(!verse.contains(17))
        #expect(sparseRecording.passage(for: chapter, verseNumbers: [16, 17, 18]) == nil)

        let completeRecording = recording(cues: [combined, cue("JHN.1.17", from: 15, to: 18)])
        let completePassage = try #require(completeRecording.passage(for: chapter, verseNumbers: [16, 17, 18]))
        #expect(completePassage.clip.endSeconds == 18)
        #expect(completePassage.verse(at: 16)?.textReferences.first?.verseStart == 17)
    }

    @Test func numericallySkippedVerseInTextDoesNotRequireACue() throws {
        let recording = recording(cues: [
            cue("JHN.1.2", from: 3, to: 5),
            cue("JHN.1.4", from: 5, to: 8)
        ])
        let passage = try #require(recording.passage(for: chapter, verseNumbers: [2, 4]))
        #expect(passage.verses.map { $0.textReferences.map(\.verseStart) } == [[2], [4]])
    }

    private func recording(cues: [BibleAudioClip.Cue]) -> BibleAudioRecording {
        BibleAudioRecording(id: "3", title: "Narrator", copyright: nil, isDramatized: false, url: url, cues: cues, untimedChapterDuration: nil)
    }

    private func cue(_ id: String, from start: TimeInterval, to end: TimeInterval) -> BibleAudioClip.Cue {
        BibleAudioClip.Cue(passageID: id, startSeconds: start, endSeconds: end)
    }
}
