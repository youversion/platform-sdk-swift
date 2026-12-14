import Testing
@testable import YouVersionPlatformCore
@testable import YouVersionPlatformReader

struct ChapterCompletionArmingTests {
    @Test
    func aChapterOpenedAtItsTopIsNotArmedUntilItsTopLeavesTheScreen() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true)
        for _ in 0..<5 {
            arming.onLeadingEdge(0)
        }
        #expect(arming.isArmed == false)

        arming.onLeadingEdge(-300)
        #expect(arming.isArmed)
    }

    @Test
    func aBounceOnAOneScreenChapterNeverArms() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true)
        arming.onLeadingEdge(-3, overflowsViewport: false)
        arming.onLeadingEdge(0, overflowsViewport: false)
        arming.onLeadingEdge(4, overflowsViewport: false)
        #expect(arming.isArmed == false)
    }

    @Test
    func aProgrammaticScrollDisarmsUntilTheTopIsSeenAgain() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true)
        arming.onProgrammaticScroll()
        arming.onLeadingEdge(-2000)
        #expect(arming.isArmed == false)

        arming.onLeadingEdge(0)
        #expect(arming.isArmed)
    }

    @Test
    func aTallChapterOpenedAtItsTopIsStillArmedAtTheBottom() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true)
        arming.onLeadingEdge(-500)
        arming.onLeadingEdge(-2000)
        #expect(arming.isArmed)
    }

    @Test
    func aSecondPassWithinTheSameVisitDoesNotCountAgain() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true)
        arming.onLeadingEdge(-2000)
        arming.consume()
        #expect(arming.isArmed == false)
        #expect(arming.hasCountedThisVisit)

        arming.onLeadingEdge(-1000)
        arming.onLeadingEdge(0)
        arming.onLeadingEdge(-2000)
        #expect(arming.isArmed == false)
    }

    @Test
    func showingAnotherChapterStartsANewVisit() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true)
        arming.onLeadingEdge(-2000)
        arming.consume()

        arming.reset(opensAtChapterTop: true)
        #expect(arming.hasCountedThisVisit == false)
        arming.onLeadingEdge(-2000)
        #expect(arming.isArmed)
    }

    @Test
    func sittingAtTheBottomDoesNotReArmOnItsOwn() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true)
        arming.onLeadingEdge(-2000)
        arming.consume()
        for _ in 0..<5 {
            arming.onLeadingEdge(-2000)
        }
        #expect(arming.isArmed == false)
    }

    @Test
    func openingMidChapterIsNotArmedUntilTheTopHasBeenSeen() {
        var arming = ChapterCompletionArming(opensAtChapterTop: false)
        arming.onLeadingEdge(-800)
        #expect(arming.isArmed == false)

        arming.onLeadingEdge(0)
        #expect(arming.isArmed)
    }

    @Test
    func resetClearsAHalfFinishedPass() {
        var arming = ChapterCompletionArming(opensAtChapterTop: false)
        arming.onLeadingEdge(-800)
        arming.reset(opensAtChapterTop: false)
        arming.onLeadingEdge(0)
        #expect(arming.isArmed == false)
    }
}

@MainActor
struct RestoredChapterTests {
    private let psalm134 = BibleReference(versionId: 111, bookId: "PSA", chapter: 134)
    private let psalm133 = BibleReference(versionId: 111, bookId: "PSA", chapter: 133)

    @Test
    func theLaunchChapterIsRestoredInAnyVersion() {
        let restored = RestoredChapter()
        restored.launch(psalm134)

        #expect(restored.isRestored(psalm134))
        #expect(restored.isRestored(BibleReference(versionId: 59, bookId: "PSA", chapter: 134)))
        #expect(restored.isRestored(psalm133) == false)
    }

    @Test
    func showingAnotherChapterEndsTheRestore() {
        let restored = RestoredChapter()
        restored.launch(psalm134)
        restored.show(psalm134)
        #expect(restored.isRestored(psalm134))

        restored.show(psalm133)
        restored.show(psalm134)
        #expect(restored.isRestored(psalm134) == false)
    }

    @Test
    func onlyTheFirstLaunchCounts() {
        let restored = RestoredChapter()
        restored.launch(psalm134)
        restored.show(psalm133)
        restored.launch(psalm133)

        #expect(restored.isRestored(psalm133) == false)
    }
}
