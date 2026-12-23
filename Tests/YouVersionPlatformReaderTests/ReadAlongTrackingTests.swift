import Testing
@testable import YouVersionPlatformReader

@MainActor
struct ReadAlongTrackingTests {
    /// Visible cues and ordinary viewport updates must leave the scroll position unchanged.
    @Test func onlyNewOffscreenCuesTriggerAutomaticScrolling() {
        let tracking = ReadAlongTracking()
        #expect(!tracking.shouldReveal(isVisible: true, changedCue: true, didSeek: false))
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: false, didSeek: false))
        #expect(tracking.shouldReveal(isVisible: false, changedCue: true, didSeek: false))
    }

    /// Following resumes after a deliberate seek or a manual return to the narrated verse.
    @Test(arguments: [false, true])
    func scrollingAwaySuspendsFollowingUntilReturningOrSeeking(seeks: Bool) {
        let tracking = ReadAlongTracking()
        tracking.isScrolling = true
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: false, didSeek: false))
        tracking.isScrolling = false
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: true, didSeek: false))
        #expect(tracking.shouldReveal(isVisible: !seeks, changedCue: false, didSeek: seeks) == seeks)
        #expect(tracking.shouldReveal(isVisible: false, changedCue: true, didSeek: false))
    }
}
