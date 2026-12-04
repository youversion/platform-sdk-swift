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
        #expect(passage.verse(at: 2)?.reference.verseStart == 1)
        #expect(passage.verse(at: 5) == nil)
        #expect(passage.verse(at: 6)?.reference.verseStart == 2)
        #expect(passage.verse(at: 6)?.reference.verseEnd == 3)
        #expect(passage.verse(at: 10)?.reference.verseStart == 4)
        #expect(passage.verse(at: 12) == nil)
        #expect(passage.adjacentVerse(to: 5.5, isNext: true)?.reference.verseStart == 2)
        #expect(passage.adjacentVerse(to: 5.5, isNext: false)?.startSeconds == 2)
        #expect(passage.adjacentVerse(to: 10, isNext: false)?.reference.verseStart == 2)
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
        #expect(passage.verses.map(\.reference.verseStart) == [1, 4])
        #expect(passage.verses.map(\.reference.verseEnd) == [3, 4])
        #expect(passage.clip.endSeconds == 9)
    }

    @Test func numericallySkippedVerseInTextDoesNotRequireACue() throws {
        let recording = recording(cues: [
            cue("JHN.1.2", from: 3, to: 5),
            cue("JHN.1.4", from: 5, to: 8)
        ])
        let passage = try #require(recording.passage(for: chapter, verseNumbers: [2, 4]))
        #expect(passage.verses.map(\.reference.verseStart) == [2, 4])
    }

    private func recording(cues: [BibleAudioClip.Cue]) -> BibleAudioRecording {
        BibleAudioRecording(id: "3", title: "Narrator", publisherName: nil, isDramatized: false, url: url, cues: cues)
    }

    private func cue(_ id: String, from start: TimeInterval, to end: TimeInterval) -> BibleAudioClip.Cue {
        BibleAudioClip.Cue(passageID: id, startSeconds: start, endSeconds: end)
    }
}
