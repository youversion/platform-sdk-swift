import Foundation

/// Decides when the reader has finished a chapter.
///
/// A chapter counts once the reader has seen its top and then reached its
/// bottom. The subtlety is a chapter that fits on one screen: its top and
/// bottom are both visible the whole time, so it must not count again every
/// time the layout settles, the reader reappears, or a programmatic scroll
/// runs.
///
/// Only an observed position changes the arming. Nothing may assert "the top
/// was passed" without having seen the top leave the viewport, which is what
/// would let a one-screen chapter record itself repeatedly.
///
/// The reader reappearing is not an observed position, so it neither arms nor
/// disarms. A chapter opened at its top and left half-read still counts once
/// the reader returns and reaches the bottom.
///
/// A chapter counts once per visit. Reading down, returning to the top and
/// reading down again does not count twice: scrolling back to re-check a verse
/// is ordinary reading, not a second reading. Only showing a different chapter
/// starts a new visit, which is the point at which the reader has genuinely
/// left this one behind.
struct ChapterCompletionArming: Equatable {
    private var hasSeenTop: Bool
    private var hasScrolledPastTop = false
    private var hasCountedThisVisit = false

    init(opensAtChapterTop: Bool) {
        hasSeenTop = opensAtChapterTop
    }

    /// Whether reaching the bottom should count the chapter now.
    var isArmed: Bool {
        hasSeenTop && !hasCountedThisVisit
    }

    /// A different chapter is being shown, which starts a new visit.
    mutating func reset(opensAtChapterTop: Bool) {
        hasSeenTop = opensAtChapterTop
        hasScrolledPastTop = false
        hasCountedThisVisit = false
    }

    /// A programmatic scroll is running. Jumping is not reading, so the chapter
    /// is disarmed until the top is observed again.
    mutating func onProgrammaticScroll() {
        hasSeenTop = false
    }

    /// The content's top edge in the viewport: zero at the top, negative once
    /// it has scrolled above the viewport.
    mutating func onLeadingEdge(_ offset: CGFloat) {
        guard !hasSeenTop else {
            return
        }
        if offset < 0 {
            hasScrolledPastTop = true
        } else if hasScrolledPastTop {
            hasSeenTop = true
        }
    }

    /// The chapter has just been counted. Another count requires a different
    /// chapter to be shown first.
    mutating func consume() {
        hasCountedThisVisit = true
        hasSeenTop = false
        hasScrolledPastTop = false
    }
}
