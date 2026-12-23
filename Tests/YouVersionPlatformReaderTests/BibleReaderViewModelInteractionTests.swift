import SwiftUI
import Testing
@testable import YouVersionPlatformCore
@testable import YouVersionPlatformReader
@testable import YouVersionPlatformUI

@MainActor
@Suite(.serialized) struct BibleReaderViewModelInteractionTests {
    private typealias Support = BibleReaderViewModelTestSupport

    /// Chapter scrolling must leave the playback ring accessible while audio controls are active.
    @Test
    func readAlongScrollKeepsPlaybackControlsVisible() {
        let viewModel = Support.makeViewModel()
        viewModel.showChrome = true
        viewModel.handleScroll(offset: -400, keepsChromeVisible: true)
        #expect(viewModel.showChrome)
        viewModel.handleScroll(offset: -600)
        #expect(!viewModel.showChrome)
    }

    @Test
    func handleScrollShowsAndHidesChromeAroundThreshold() {
        let viewModel = Support.makeViewModel()
        viewModel.showChrome = true

        viewModel.handleScroll(offset: -5)
        #expect(viewModel.showChrome)

        viewModel.handleScroll(offset: -30)
        #expect(viewModel.showChrome == false)

        viewModel.handleScroll(offset: -25)
        #expect(viewModel.showChrome == false)

        viewModel.handleScroll(offset: -5)
        #expect(viewModel.showChrome)

        viewModel.handleScroll(offset: 0)
        #expect(viewModel.showChrome)
    }

    @Test
    func handleScrollRebasesAfterToolbarLayoutChanges() {
        let viewModel = Support.makeViewModel()

        viewModel.handleScroll(offset: -90)
        #expect(!viewModel.showChrome)

        viewModel.handleScroll(offset: -26, isLayoutChange: true)
        #expect(viewModel.lastScrollOffset == -26)
        #expect(!viewModel.showChrome)

        viewModel.handleScroll(offset: -35)
        #expect(!viewModel.showChrome)
        viewModel.handleScroll(offset: -10)
        #expect(viewModel.showChrome)

        viewModel.handleScroll(offset: -74, isLayoutChange: true)
        #expect(viewModel.showChrome)
    }

    @Test
    func handleScrollTracksOffsetButLeavesChromeWhileChangingChapter() {
        let viewModel = Support.makeViewModel()
        viewModel.isChangingChapter = true
        viewModel.lastScrollOffset = -30
        viewModel.showChrome = true

        viewModel.handleScroll(offset: -100)

        #expect(viewModel.lastScrollOffset == -100)
        #expect(viewModel.showChrome)
    }

    /// Only a resolved version awaiting reference alignment should retain the previous audio slot.
    @Test func audioRequestDistinguishesMissingVersionsFromPendingAlignment() {
        let viewModel = Support.makeViewModel()
        #expect(!viewModel.audioRequest.isWaitingForVersion)
        viewModel.versionsViewModel.switchToVersion(Support.makeBibleVersion(id: Support.versionId + 1))
        #expect(viewModel.audioRequest.isWaitingForVersion)
        viewModel.showBookIntro = true
        #expect(!viewModel.audioRequest.isWaitingForVersion)
        viewModel.showBookIntro = false
        viewModel.versionsViewModel.switchToVersion(Support.makeBibleVersion(id: Support.versionId))
        #expect(!viewModel.audioRequest.isWaitingForVersion)
    }

    @Test
    func audioRequestUsesIndexedVerseIDsFromTheMatchingChapter() throws {
        let index = """
            {
              "id": 3034,
              "BibleBooks": [{"id": "MAT", "chapters": [
                {"id": "18", "verses": [{"id": "1"}]},
                {"passage_id": "MAT.17", "verses": [{"id": "20"}, {"passage_id": "MAT.17.22"}, {"id": "MAT.17.23"}]},
                {"id": "16", "verses": [{"id": "20"}, {"id": "unknown"}]}
              ]}]
            }
            """
        let version = try JSONDecoder().decode(BibleVersion.self, from: Data(index.utf8))
        let chapter = BibleReference(versionId: version.id, bookId: "MAT", chapter: 17)
        let viewModel = Support.makeViewModel(reference: chapter)
        viewModel.versionsViewModel.switchToVersion(version)

        #expect(viewModel.audioRequest.reference == chapter)
        #expect(viewModel.audioRequest.verseNumbers == [20, 22, 23])

        viewModel.goToAudioChapter(BibleReference(versionId: version.id, bookId: "MAT", chapter: 16))
        #expect(viewModel.audioRequest.verseNumbers.isEmpty)
    }

    @Test
    func chapterNavigationFollowsIndexedNumbersAcrossGapsAndBooks() throws {
        let index = """
            {
              "id": 3034,
              "BibleBooks": [
                {"id": "MAT", "chapters": [{"id": "MAT.20"}, {"id": "17"}]},
                {"id": "MRK", "chapters": []},
                {"id": "LUK", "intro": {"id": "INTRO"}, "chapters": [{"passage_id": "LUK.3"}]}
              ]
            }
            """
        let version = try JSONDecoder().decode(BibleVersion.self, from: Data(index.utf8))
        let first = BibleReference(versionId: version.id, bookId: "MAT", chapter: 17)
        let second = BibleReference(versionId: version.id, bookId: "MAT", chapter: 20)
        let third = BibleReference(versionId: version.id, bookId: "LUK", chapter: 3)
        let viewModel = Support.makeViewModel(reference: first)
        viewModel.versionsViewModel.switchToVersion(version)

        #expect(viewModel.adjacentChapter(isNext: false) == nil)
        #expect(viewModel.adjacentChapter(isNext: true) == second)
        viewModel.goToAudioChapter(second)
        #expect(viewModel.adjacentChapter(isNext: false) == first)
        #expect(viewModel.adjacentChapter(isNext: true) == third)

        viewModel.goToNextChapter()
        #expect(viewModel.showBookIntro)
        viewModel.goToNextChapter()
        #expect(viewModel.reference == third)
        #expect(!viewModel.showBookIntro)
        #expect(viewModel.adjacentChapter(isNext: false) == second)
        #expect(viewModel.adjacentChapter(isNext: true) == nil)
    }

    @Test
    func handleVerseTapWithFootnoteActionShowsFootnotes() {
        let viewModel = Support.makeViewModel()
        let reference = BibleReference(versionId: Support.versionId, bookId: "JHN", chapter: 3, verse: 16)
        let footnote = BibleFootnote(text: BibleAttributedString("Footnote"), reference: reference, id: "one")

        viewModel.handleVerseTap(
            reference: reference,
            actionType: BibleVersionRendering.LinkSchemes.footnote.rawValue,
            footnotes: [footnote], allowsVerseSelection: false
        )

        #expect(viewModel.showingFootnotes)
        #expect(viewModel.footnotesToDisplay == [footnote])
    }

    @Test
    func handleVerseTapUsesCustomVerseTapHandlerBeforeSelection() {
        let reference = BibleReference(versionId: Support.versionId, bookId: "JHN", chapter: 3, verse: 16)
        var tappedReference: BibleReference?
        let viewModel = Support.makeViewModel(onVerseTap: { tappedReference = $0 })

        viewModel.handleVerseTap(reference: reference, actionType: "", footnotes: [], allowsVerseSelection: false)

        #expect(tappedReference == reference)
        #expect(viewModel.selectedVerses.isEmpty)
        #expect(viewModel.showingVerseActionsDrawer == false)
    }

    @Test
    func handleVerseTapTogglesSelectionWhenSignedIn() {
        Support.clearReaderDefaults()
        let viewModel = Support.makeViewModel(isSignedIn: true)
        let reference = BibleReference(versionId: Support.versionId, bookId: "JHN", chapter: 3, verse: 16)

        viewModel.handleVerseTap(reference: reference, actionType: "", footnotes: [])

        #expect(viewModel.selectedVerses == [reference])
        #expect(viewModel.showingVerseActionsDrawer)

        viewModel.handleVerseTap(reference: reference, actionType: "", footnotes: [])

        #expect(viewModel.selectedVerses.isEmpty)
        #expect(viewModel.showingVerseActionsDrawer == false)
    }

    @Test
    func removeVerseSelectionClearsSelectionAndHidesDrawer() {
        let viewModel = Support.makeViewModel()
        viewModel.selectedVerses = [
            BibleReference(versionId: Support.versionId, bookId: "JHN", chapter: 3, verse: 16),
        ]
        viewModel.showingVerseActionsDrawer = true

        viewModel.removeVerseSelection()

        #expect(viewModel.selectedVerses.isEmpty)
        #expect(viewModel.showingVerseActionsDrawer == false)
    }

    @Test
    func shareableURLAndTitleUsesMergedSelectionAndCurrentVersion() throws {
        let viewModel = Support.makeViewModel()
        let version = Support.makeBibleVersion(id: Support.versionId)
        viewModel.versionsViewModel.switchToVersion(version)
        viewModel.selectedVerses = [
            BibleReference(versionId: Support.versionId, bookId: "JHN", chapter: 3, verse: 17),
            BibleReference(versionId: Support.versionId, bookId: "JHN", chapter: 3, verse: 16),
        ]

        let result = try #require(viewModel.shareableURLAndTitleForSelection)

        #expect(result.0.absoluteString == "https://www.bible.com/bible/3034/JHN.3.16-17.TST")
        #expect(result.1 == "John 3:16-17 TST")
    }

    @Test
    func shareableURLAndTitleReturnsNilWithoutVersionOrReferences() {
        let viewModel = Support.makeViewModel()

        #expect(viewModel.shareableURLAndTitleForSelection == nil)

        viewModel.versionsViewModel.switchToVersion(Support.makeBibleVersion(id: Support.versionId))
        #expect(viewModel.shareableURLAndTitleFor(references: []) == nil)
    }

    @Test
    func shareableVerseTextReturnsEmptyStringForEmptySelection() async {
        let viewModel = Support.makeViewModel()

        let text = await viewModel.shareableVerseText(references: [])

        #expect(text == "")
    }

    @Test
    func handleVerseActionCopyWithEmptySelectionDoesNothing() {
        let viewModel = Support.makeViewModel()
        viewModel.showingVerseActionsDrawer = true

        viewModel.handleVerseActionCopy()

        #expect(viewModel.showingVerseActionsDrawer)
        #expect(viewModel.selectedVerses.isEmpty)
    }
}
