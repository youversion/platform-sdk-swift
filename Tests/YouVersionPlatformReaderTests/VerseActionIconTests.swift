import SwiftUI
import Testing
@testable import YouVersionPlatformReader
import YouVersionPlatformUI

@MainActor
struct VerseActionIconTests {
    /// Only Save has a count badge. Its overlay must leave the icon size unchanged.
    @Test func iconsKeepTwentyPointBounds() throws {
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel()
        let bookmark = Image(decorative: "bookmark", bundle: .YouVersionUIBundle)
        let icons = [
            VerseActionIcon(image: bookmark),
            VerseActionIcon(image: bookmark, badgeCount: 1),
            VerseActionIcon(image: bookmark, badgeCount: 123),
            VerseActionIcon(image: Image(systemName: "square.on.square")),
            VerseActionIcon(image: Image(systemName: "square.and.arrow.up"))
        ]
        for icon in icons {
            let rendered = try #require(ImageRenderer(content: icon.environment(viewModel)).cgImage)
            #expect(rendered.width == 20)
            #expect(rendered.height == 20)
        }
    }
}
