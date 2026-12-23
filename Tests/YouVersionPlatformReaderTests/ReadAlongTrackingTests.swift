import Foundation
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

    /// Oversized paragraphs should not jump to the top while the reader is inside them.
    @Test func oversizedBlockCanRemainVisible() {
        let viewport = CGRect(x: 0, y: 100, width: 400, height: 200)
        let marker = CGRect(x: 0, y: 0, width: 1, height: 450)
        #expect(ReadAlongTracking.isVisible(marker, in: viewport))
        #expect(!ReadAlongTracking.isVisible(marker.offsetBy(dx: 0, dy: 300), in: viewport))
        #expect(!ReadAlongTracking.isVisible(CGRect(x: 0, y: 280, width: 1, height: 40), in: viewport))
    }

    /// A swipe may move the current marker offscreen after the finger has lifted.
    @Test func decelerationSuspendsFollowingUntilSeek() {
        let tracking = ReadAlongTracking()
        #expect(!tracking.shouldReveal(isVisible: true, changedCue: true, didSeek: false))
        tracking.isScrolling = true
        tracking.endDrag()
        tracking.trackDeceleration()
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: false, didSeek: false))
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: true, didSeek: false))
        #expect(tracking.shouldReveal(isVisible: false, changedCue: false, didSeek: true))
    }

    /// Beginning a drag suspends following even if offscreen geometry does not change.
    @Test func dragWhileAlreadyOffscreenSuspendsFollowing() {
        let tracking = ReadAlongTracking()
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: false, didSeek: false))
        tracking.isScrolling = true
        tracking.isScrolling = false
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: true, didSeek: false))
    }
}
