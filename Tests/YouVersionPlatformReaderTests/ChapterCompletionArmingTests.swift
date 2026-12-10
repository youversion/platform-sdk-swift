import Testing
@testable import YouVersionPlatformCore
@testable import YouVersionPlatformReader

struct ChapterCompletionArmingTests {
    @Test
    func aOneScreenChapterIsNotArmedUntilTheUserDrags() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true)
        for _ in 0..<5 {
            arming.onLeadingEdge(0, overflowsViewport: false)
        }
        #expect(arming.isArmed == false)

        arming.onUserDrag(topIsVisible: true)
        #expect(arming.isArmed)
    }

    @Test
    func aOneScreenChapterCountsOnceOnTheFirstDrag() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true)
        arming.onUserDrag(topIsVisible: true)
        #expect(arming.isArmed)

        arming.consume()
        arming.onUserDrag(topIsVisible: true)
        arming.onLeadingEdge(0, overflowsViewport: false)
        #expect(arming.isArmed == false)
    }

    @Test
    func aBounceCountsAsTheUserMoving() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true)
        arming.onLeadingEdge(-3, overflowsViewport: false)
        #expect(arming.isArmed)
    }

    @Test
    func aProgrammaticScrollDisarmsUntilTheTopIsSeenAgain() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true)
        arming.onProgrammaticScroll()
        arming.onLeadingEdge(0)
        #expect(arming.isArmed == false)

        arming.onLeadingEdge(-300)
        arming.onLeadingEdge(0)
        #expect(arming.isArmed)
    }

    @Test
    func aDragAwayFromTheTopDoesNotArm() {
        var arming = ChapterCompletionArming(opensAtChapterTop: false)
        arming.onLeadingEdge(-800)
        arming.onUserDrag(topIsVisible: false)
        #expect(arming.isArmed == false)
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

        arming.onLeadingEdge(-1000)
        arming.onLeadingEdge(0)
        arming.onUserDrag(topIsVisible: true)
        #expect(arming.isArmed == false)
    }

    @Test
    func showingAnotherChapterStartsANewVisit() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true)
        arming.onLeadingEdge(-2000)
        arming.consume()

        arming.reset(opensAtChapterTop: true)
        #expect(arming.isArmed == false)

        arming.onUserDrag(topIsVisible: true)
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
    func aOneScreenChapterOpenedMidWayNeverSelfArms() {
        var arming = ChapterCompletionArming(opensAtChapterTop: false)
        for _ in 0..<5 {
            arming.onLeadingEdge(0, overflowsViewport: false)
        }
        #expect(arming.isArmed == false)
    }

    @Test
    func aOneScreenChapterOpenedMidWayArmsOnADrag() {
        var arming = ChapterCompletionArming(opensAtChapterTop: false)
        arming.onLeadingEdge(0, overflowsViewport: false)
        arming.onUserDrag(topIsVisible: true)
        #expect(arming.isArmed)
    }

    @Test
    func aOneScreenChapterOpenedMidWayDoesNotArmFromABounce() {
        var arming = ChapterCompletionArming(opensAtChapterTop: false)
        arming.onLeadingEdge(-3, overflowsViewport: false)
        arming.onLeadingEdge(0, overflowsViewport: false)
        #expect(arming.isArmed == false)
    }

    @Test
    func resetClearsAHalfFinishedPass() {
        var arming = ChapterCompletionArming(opensAtChapterTop: false)
        arming.onLeadingEdge(-800)
        arming.reset(opensAtChapterTop: false)
        arming.onLeadingEdge(0)
        #expect(arming.isArmed == false)
    }

    @Test
    func aRestoredChapterReadDownFromTheTopCounts() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true, restoredOnLaunch: true)
        arming.onUserDrag(topIsVisible: true)
        #expect(arming.isArmed == false)

        arming.onLeadingEdge(-400)
        arming.onLeadingEdge(-2000)
        #expect(arming.isArmed)
    }

    @Test
    func aRestoredOneScreenChapterNeverCounts() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true, restoredOnLaunch: true)
        arming.onUserDrag(topIsVisible: true)
        arming.onLeadingEdge(-3, overflowsViewport: false)
        arming.onLeadingEdge(0, overflowsViewport: false)
        arming.onLeadingEdge(-2, overflowsViewport: false)
        arming.onUserDrag(topIsVisible: true)
        #expect(arming.isArmed == false)
    }

    @Test
    func aProgrammaticScrollTakesAwayTheTopARestoredChapterOpenedAt() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true, restoredOnLaunch: true)
        arming.onProgrammaticScroll()
        arming.onLeadingEdge(-2000)
        #expect(arming.isArmed == false)

        arming.onLeadingEdge(0)
        #expect(arming.isArmed)
    }

    @Test
    func aChapterCountsOnDisplayOncePerVisitUnlessRestored() {
        var arming = ChapterCompletionArming(opensAtChapterTop: false)
        #expect(arming.countsOnDisplay)

        arming.consume()
        #expect(arming.countsOnDisplay == false)

        arming.reset(opensAtChapterTop: true, restoredOnLaunch: true)
        #expect(arming.countsOnDisplay == false)
    }

    @Test
    func aRestoredChapterLeftForAnotherStartsAnOrdinaryVisit() {
        var arming = ChapterCompletionArming(opensAtChapterTop: true, restoredOnLaunch: true)
        arming.reset(opensAtChapterTop: true)
        arming.onUserDrag(topIsVisible: true)
        #expect(arming.isArmed)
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
