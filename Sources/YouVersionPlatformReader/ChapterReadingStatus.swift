import Foundation
import YouVersionPlatformCore

/// Where the reader is in counting the shown chapter as read.
public struct ChapterReadingStatus: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        /// The chapter is taller than the screen and counts once it is read to its end.
        case scrollToEnd
        /// The chapter fits on screen and counts once its reading time runs out.
        case timing
        /// The reading time is paused, for example while the app is in the background.
        case paused
        /// The chapter was restored at launch, so it does not count by reading time.
        case restoredAtLaunch
        /// The chapter has been counted during this visit.
        case counted
    }

    public let reference: BibleReference
    public let phase: Phase
    /// The reading time left, while the phase is ``Phase/timing`` or ``Phase/paused``.
    public let remaining: Duration?

    public init(reference: BibleReference, phase: Phase, remaining: Duration? = nil) {
        self.reference = reference
        self.phase = phase
        self.remaining = remaining
    }

    /// The whole seconds left, rounded up.
    public var remainingSeconds: Int? {
        guard let remaining else {
            return nil
        }
        let components = remaining.components
        return Int(components.seconds) + (components.attoseconds > 0 ? 1 : 0)
    }

    public static func == (lhs: ChapterReadingStatus, rhs: ChapterReadingStatus) -> Bool {
        lhs.reference == rhs.reference && lhs.phase == rhs.phase && lhs.remainingSeconds == rhs.remainingSeconds
    }
}
