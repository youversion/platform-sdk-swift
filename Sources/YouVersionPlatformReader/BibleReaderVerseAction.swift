import Foundation
import SwiftUI
import YouVersionPlatformCore

/// An action in the reader's verse drawer. Use ``BibleReaderView/verseActions(_:)`` to
/// reorder or omit built-in actions and append host-specific buttons.
public struct BibleReaderVerseAction: Identifiable, Sendable {
    /// Opens the shared verse highlight palette when sign-in is enabled.
    public static let highlight = Self(id: "highlight", kind: .highlight)
    /// Opens the built-in Notes create drawer when sign-in is enabled.
    public static let save = Self(id: "save", kind: .save)
    /// Copies selected verses on supported platforms.
    public static let copy = Self(id: "copy", kind: .copy)
    /// Shares selected verses on supported platforms.
    public static let share = Self(id: "share", kind: .share)

    /// The reader's default actions in display order, before sign-in and platform filtering.
    public static let defaults: [Self] = [.highlight, .save, .copy, .share]

    /// Stable identity, unique within the configured action list.
    public let id: String
    let kind: Kind
    let title: LocalizedStringResource?
    let image: Image?
    let action: (@MainActor @Sendable ([BibleReference]) -> Void)?

    enum Kind: Sendable {
        case highlight, save, copy, share, custom
    }

    /// Creates a custom button with an image, such as an asset image or an SF Symbol.
    ///
    /// Supply an ID unique within the action list. Use an app-specific prefix, such as
    /// `"myApp.addToReadingList"`, to avoid collisions with future default actions.
    ///
    /// After the drawer closes and the selection clears, the callback receives sorted
    /// references merged into contiguous ranges.
    public init(
        id: String,
        title: LocalizedStringResource,
        image: Image,
        action: @escaping @MainActor @Sendable ([BibleReference]) -> Void
    ) {
        self.id = id
        kind = .custom
        self.title = title
        self.image = image
        self.action = action
    }

    private init(id: String, kind: Kind) {
        self.id = id
        self.kind = kind
        title = nil
        image = nil
        action = nil
    }
}

extension Array where Element == BibleReaderVerseAction {
    /// Preserves the host's order while removing actions that require an account.
    func visibleActions(isSignInEnabled: Bool) -> Self {
        filter { action in
            switch action.kind {
            case .highlight, .save: isSignInEnabled
            case .custom: true
            case .copy, .share:
#if os(tvOS)
                false
#else
                true
#endif
            }
        }
    }
}
