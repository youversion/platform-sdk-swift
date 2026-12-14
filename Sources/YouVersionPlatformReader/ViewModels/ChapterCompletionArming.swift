import Foundation
import YouVersionPlatformCore

/// Decides when the reader has finished a chapter taller than the screen.
///
/// Such a chapter counts once the reader has seen its top, scrolled it out of
/// view, and reached its bottom. Showing a chapter, the layout settling or a
/// programmatic scroll never counts it on their own. A chapter that fits on
/// one screen counts by its reading time instead, see ``ChapterReadingTime``.
///
/// A chapter counts once per visit. Only showing a different chapter starts a
/// new visit.
struct ChapterCompletionArming: Equatable {
    private var hasSeenTop = false
    private var hasScrolledPastTop = false
    private(set) var hasCountedThisVisit = false
    private var hasUserMoved = false

    init(opensAtChapterTop: Bool) {
        reset(opensAtChapterTop: opensAtChapterTop)
    }

    /// Whether reaching the bottom should count the chapter now.
    var isArmed: Bool {
        hasSeenTop && hasUserMoved && !hasCountedThisVisit
    }

    /// A different chapter is being shown, which starts a new visit.
    mutating func reset(opensAtChapterTop: Bool) {
        hasSeenTop = opensAtChapterTop
        hasScrolledPastTop = false
        hasUserMoved = false
        hasCountedThisVisit = false
    }

    /// A programmatic scroll is running. Jumping is not reading, so the chapter
    /// is disarmed until the top is observed again.
    mutating func onProgrammaticScroll() {
        hasSeenTop = false
    }

    /// The content's top edge in the viewport: zero at the top, negative once
    /// it has scrolled above the viewport. A chapter that does not overflow the
    /// viewport only goes negative while it bounces.
    mutating func onLeadingEdge(_ offset: CGFloat, overflowsViewport: Bool = true) {
        let topLeft = offset < 0 && overflowsViewport
        if topLeft {
            hasUserMoved = true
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

    /// The chapter has just been counted. Another count requires a different
    /// chapter to be shown first.
    mutating func consume() {
        hasCountedThisVisit = true
        hasSeenTop = false
        hasScrolledPastTop = false
    }
}

/// How long a chapter that fits on one screen must be read before it counts.
enum ChapterReadingTime {
    static let minimum: Duration = .seconds(5)
    static let wordsPerSecond = 6

    static func forVerseWords(_ words: Int) -> Duration {
        let seconds = (words + wordsPerSecond - 1) / wordsPerSecond
        return max(minimum, .seconds(seconds))
    }
}

/// The chapter the reader restored at launch, until another chapter is shown.
@MainActor
final class RestoredChapter {
    private var hasLaunched = false
    private var chapter: String?

    /// Marks `reference` as the chapter restored at launch. Only the first call
    /// in a process has an effect, so later readers never become restored.
    func launch(_ reference: BibleReference) {
        guard !hasLaunched else {
            return
        }
        hasLaunched = true
        chapter = Self.key(reference)
    }

    /// Records that `reference` is on screen. Showing any other chapter clears
    /// the restored chapter for the rest of the process.
    func show(_ reference: BibleReference) {
        if chapter != Self.key(reference) {
            chapter = nil
        }
    }

    /// Whether `reference` is still the chapter restored at launch.
    func isRestored(_ reference: BibleReference) -> Bool {
        chapter == Self.key(reference)
    }

    private static func key(_ reference: BibleReference) -> String {
        "\(reference.bookUSFM.uppercased()).\(reference.chapter)"
    }
}
