import SwiftUI
import Testing
@testable import YouVersionPlatformReader
import YouVersionPlatformUI

@MainActor
struct VerseActionIconTests {
    @Test(arguments: [0, 1, 123])
    func iconsKeepTwentyPointBounds(count: Int) throws {
        let images = [
            Image(decorative: "bookmark", bundle: .YouVersionUIBundle),
            Image(systemName: "square.on.square"),
            Image(systemName: "square.and.arrow.up")
        ]
        for image in images {
            let icon = VerseActionIcon(image: image, badgeCount: count)
                .environment(BibleReaderViewModel.preview)
            let rendered = try #require(ImageRenderer(content: icon).cgImage)
            #expect(rendered.width == 20)
            #expect(rendered.height == 20)
        }
    }
}
