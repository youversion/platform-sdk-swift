import Foundation
import YouVersionPlatformCore

/// Decides when the reader has finished a chapter.
///
/// A chapter counts once the reader has seen its top, the user has moved the
/// content, and its bottom is in view. Showing a chapter, the layout settling
/// or a programmatic scroll never counts it on their own.
///
/// A chapter that fits on one screen cannot scroll its top out of view, so a
/// drag while the top is visible stands in for having seen it. Such a chapter
/// also counts once it has stayed on screen for a short dwell, so a reader who
/// never touches it still has it counted.
///
/// A chapter restored at launch was not opened by the user this session. It
/// counts only once its top has actually scrolled out of view, which a chapter
/// that fits on one screen can never do.
///
/// A chapter counts once per visit. Only showing a different chapter starts a
/// new visit.
struct ChapterCompletionArming: Equatable {
    private var hasSeenTop = false
    private var hasScrolledPastTop = false
    private var hasCountedThisVisit = false
    private var restoredOnLaunch = false
    private var restoredAtTop = false
    private var hasUserMoved = false

    init(opensAtChapterTop: Bool, restoredOnLaunch: Bool = false) {
        reset(opensAtChapterTop: opensAtChapterTop, restoredOnLaunch: restoredOnLaunch)
    }

    /// Whether reaching the bottom should count the chapter now.
    var isArmed: Bool {
        hasSeenTop && hasUserMoved && !hasCountedThisVisit
    }

    /// Whether a chapter that fits on one screen may count from being shown.
    var countsOnDisplay: Bool {
        !restoredOnLaunch && !hasCountedThisVisit
    }

    /// A different chapter is being shown, which starts a new visit.
    mutating func reset(opensAtChapterTop: Bool, restoredOnLaunch: Bool = false) {
        self.restoredOnLaunch = restoredOnLaunch
        hasSeenTop = opensAtChapterTop && !restoredOnLaunch
        restoredAtTop = opensAtChapterTop && restoredOnLaunch
        hasScrolledPastTop = false
        hasUserMoved = false
        hasCountedThisVisit = false
    }

    /// A programmatic scroll is running. Jumping is not reading, so the chapter
    /// is disarmed until the top is observed again.
    mutating func onProgrammaticScroll() {
        hasSeenTop = false
        restoredAtTop = false
    }

    /// The content's top edge in the viewport: zero at the top, negative once
    /// it has scrolled above the viewport. A chapter that does not overflow the
    /// viewport only goes negative while it bounces.
    mutating func onLeadingEdge(_ offset: CGFloat, overflowsViewport: Bool = true) {
        let topLeft = offset < 0 && overflowsViewport
        if offset < 0 {
            hasUserMoved = true
            if restoredAtTop && topLeft {
                restoredAtTop = false
                hasSeenTop = true
            }
        }
        guard !hasSeenTop else {
            return
        }
        if topLeft {
            hasScrolledPastTop = true
        } else if offset >= 0 && hasScrolledPastTop {
            hasSeenTop = true
        }
    }

    /// The user dragged the content.
    mutating func onUserDrag(topIsVisible: Bool) {
        hasUserMoved = true
        guard !restoredOnLaunch && topIsVisible else {
            return
        }
        hasSeenTop = true
    }

    /// The chapter has just been counted. Another count requires a different
    /// chapter to be shown first.
    mutating func consume() {
        hasCountedThisVisit = true
        hasSeenTop = false
        hasScrolledPastTop = false
        restoredAtTop = false
    }
}

/// The chapter the reader restored at launch, until another chapter is shown.
@MainActor
final class RestoredChapter {
    private var hasLaunched = false
    private var chapter: String?

    func launch(_ reference: BibleReference) {
        guard !hasLaunched else {
            return
        }
        hasLaunched = true
        chapter = Self.key(reference)
    }

    func show(_ reference: BibleReference) {
        if chapter != Self.key(reference) {
            chapter = nil
        }
    }

    func isRestored(_ reference: BibleReference) -> Bool {
        chapter == Self.key(reference)
    }

    private static func key(_ reference: BibleReference) -> String {
        "\(reference.bookUSFM.uppercased()).\(reference.chapter)"
    }
}
