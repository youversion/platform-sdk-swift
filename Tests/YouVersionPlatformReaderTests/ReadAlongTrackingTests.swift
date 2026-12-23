import Foundation
import Testing
@testable import YouVersionPlatformReader

@MainActor
struct ReadAlongTrackingTests {
    /// Visible cues and ordinary viewport updates must leave the scroll position unchanged.
    @Test func onlyNewOffscreenCuesTriggerAutomaticScrolling() {
        let tracking = ReadAlongTracking()
        #expect(!tracking.shouldReveal(isVisible: true, changedCue: true, seekCount: 0))
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: false, seekCount: 0))
        #expect(tracking.shouldReveal(isVisible: false, changedCue: true, seekCount: 0))
    }

    /// Following resumes after a deliberate seek or a manual return to the narrated verse.
    @Test(arguments: [false, true])
    func scrollingAwaySuspendsFollowingUntilReturningOrSeeking(seeks: Bool) {
        let tracking = ReadAlongTracking()
        tracking.isScrolling = true
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: false, seekCount: 0))
        tracking.isScrolling = false
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: true, seekCount: 0))
        #expect(tracking.shouldReveal(isVisible: !seeks, changedCue: false, seekCount: seeks ? 1 : 0) == seeks)
        #expect(tracking.shouldReveal(isVisible: false, changedCue: true, seekCount: seeks ? 1 : 0))
    }

    /// Scrolling before playback must not hide the first narrated verse, even just after a drag.
    @Test func scrollingBeforePlaybackStillRevealsFirstCue() {
        let tracking = ReadAlongTracking()
        let start = ContinuousClock.now
        tracking.isScrolling = true
        tracking.endDrag(at: start)
        #expect(tracking.shouldReveal(isVisible: false, changedCue: true, seekCount: 0, at: start))
    }

    /// Backgrounding closes audio without necessarily rebuilding the reader.
    @Test func newSessionFollowsAfterSuspendedPlayback() {
        let tracking = ReadAlongTracking()
        let viewport = CGRect(x: 0, y: 0, width: 400, height: 200)
        tracking.viewport = viewport
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: false, seekCount: 1))
        tracking.isScrolling = true
        tracking.endDrag()
        tracking.resetSession()
        #expect(tracking.viewport == viewport)
        #expect(tracking.shouldReveal(isVisible: false, changedCue: true, seekCount: 1))
    }

    /// Creating or rebuilding the marker cannot interrupt a manual scroll.
    @Test func initialSampleDoesNotImplySeek() {
        let tracking = ReadAlongTracking()
        tracking.isScrolling = true
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: true, seekCount: 3))
        tracking.isScrolling = false
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: true, seekCount: 3))
        #expect(tracking.shouldReveal(isVisible: false, changedCue: false, seekCount: 4))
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
        #expect(!tracking.shouldReveal(isVisible: true, changedCue: true, seekCount: 0))
        tracking.isScrolling = true
        let start = ContinuousClock.now
        tracking.endDrag(at: start)
        tracking.trackDeceleration(at: start.advanced(by: .milliseconds(90)))
        let coasting = start.advanced(by: .milliseconds(180))
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: false, seekCount: 0, at: coasting))
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: true, seekCount: 0, at: start.advanced(by: .seconds(1))))
        #expect(tracking.shouldReveal(isVisible: false, changedCue: false, seekCount: 1))
    }

    /// Beginning a drag suspends following even if offscreen geometry does not change.
    @Test func dragWhileAlreadyOffscreenSuspendsFollowing() {
        let tracking = ReadAlongTracking()
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: false, seekCount: 0))
        tracking.isScrolling = true
        tracking.isScrolling = false
        #expect(!tracking.shouldReveal(isVisible: false, changedCue: true, seekCount: 0))
    }
}
