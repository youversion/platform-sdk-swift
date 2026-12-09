#if canImport(UIKit)
import SwiftUI
import Testing
import UIKit
@testable import YouVersionPlatformReader

@MainActor
struct SavedNoteTextTests {
    private let viewModel = BibleReaderViewModelTestSupport.makeViewModel()

    @Test
    func onlyTextLongerThanSixLinesCollapsesBehindAButton() async throws {
        let sixLines = try await renderedHeight(lineCount: 6)
        let sevenLines = try await renderedHeight(lineCount: 7)
        let twelveLines = try await renderedHeight(lineCount: 12)
        #expect(sevenLines - sixLines >= 44)
        #expect(abs(twelveLines - sevenLines) < 1)
    }

    private func renderedHeight(lineCount: Int) async throws -> CGFloat {
        let text = (1...lineCount).map { "Line \($0)" }.joined(separator: "\n")
        let host = UIHostingController(rootView: SavedNoteText(text: text, cardTitle: "Title").environment(viewModel))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 2000))
        window.rootViewController = host
        window.isHidden = false
        for _ in 0..<5 {
            host.view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(50))
        }
        return host.sizeThatFits(in: CGSize(width: 320, height: CGFloat.greatestFiniteMagnitude)).height
    }
}
#endif
