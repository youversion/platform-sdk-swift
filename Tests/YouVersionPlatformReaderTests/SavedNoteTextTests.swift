#if canImport(UIKit)
import SwiftUI
import Testing
import UIKit
@testable import YouVersionPlatformReader

@MainActor
struct SavedNoteTextTests {
    private let viewModel = BibleReaderViewModelTestSupport.makeViewModel()

    @Test(arguments: [(6, false), (7, true), (12, true)])
    func onlyTextLongerThanSixLinesShowsMore(lineCount: Int, showsMore: Bool) async throws {
        let host = try await renderedHost(lineCount: lineCount)
        #expect(accessibilityLabels(in: host.view).contains { $0.hasPrefix("\(String.localized("showMore")),") } == showsMore)
    }

    private func renderedHost(lineCount: Int) async throws -> UIHostingController<some View> {
        let text = (1...lineCount).map { "Line \($0)" }.joined(separator: "\n")
        let host = UIHostingController(rootView: SavedNoteText(text: text, cardTitle: "Title").environment(viewModel))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 2000))
        window.rootViewController = host
        window.isHidden = false
        for _ in 0..<5 {
            host.view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(50))
        }
        return host
    }

    private func accessibilityLabels(in view: UIView) -> [String] {
        (view.accessibilityElements ?? []).compactMap { ($0 as? NSObject)?.accessibilityLabel }
    }
}
#endif
