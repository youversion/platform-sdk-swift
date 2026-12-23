import SwiftUI

/// Keeps safe-area and viewport adjustments from reversing the Reader's scroll chrome.
struct ReaderScrollTracking: ViewModifier {
    let viewModel: BibleReaderViewModel
    let keepsChromeVisible: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18.0, macOS 15.0, tvOS 18.0, *) {
            content.onScrollGeometryChange(for: Sample.self) { geometry in
                Sample(
                    offset: -(geometry.contentOffset.y + geometry.contentInsets.top),
                    insets: geometry.contentInsets,
                    viewport: geometry.containerSize
                )
            } action: { oldValue, newValue in
                viewModel.handleScroll(
                    offset: newValue.offset,
                    isLayoutChange: oldValue.insets != newValue.insets || oldValue.viewport != newValue.viewport,
                    keepsChromeVisible: keepsChromeVisible
                )
            }
        } else {
            content.coordinateSpace(.named("scrollView"))
        }
    }

    private struct Sample: Equatable {
        let offset: CGFloat
        let insets: EdgeInsets
        let viewport: CGSize
    }
}
