import SwiftUI
import YouVersionPlatformCore
import YouVersionPlatformUI

/// Provides the custom picker and action-button content for a reader navigation bar.
/// ReaderContent positions the bar above or below the reading area.
struct ReaderNavigationBar: View {
    private static let bottomBarMaximumWidth: CGFloat = 600
    private static let leadingPadding: CGFloat = 16
    private static let verticalPadding: CGFloat = 8
    static let actionRowHeight: CGFloat = 44 + 2 * verticalPadding
    // Assumed gap between the floating iPad tab row and the bottom of the top safe area,
    // calibrated from simulator captures rather than a documented system metric.
    // Subtracting this gap and our action-row height from the top safe-area inset aligns
    // Search/Menu beside the tabs. This assumes that inset represents the system tab area
    // without additional host headers or banners; those or changed system metrics can shift alignment.
    static let assumedTopTabRowBottomSpacing: CGFloat = 12

    @Environment(BibleReaderViewModel.self) private var viewModel
    @Environment(ReaderAudioViewModel.self) private var audio
    @Environment(\.readerAudioDrawerUXEnabled) private var usesAudioDrawer
    let layout: ReaderNavigationLayout
    let isUpperBar: Bool
    let width: CGFloat

    @ScaledMetric(relativeTo: .subheadline) private var preferredPickerWidth = 392
    var cornerInsets = EdgeInsets()

    var body: some View {
        Group {
            if isUpperBar {
                upperBar
            } else {
                lowerBar
            }
        }
        .padding(.vertical, laysOutExpandedChrome ? Self.verticalPadding : 0)
        .background {
            if isUpperBar {
                viewModel.readerCanvasPrimaryColor
            } else {
                LinearGradient(
                    stops: [
                        Gradient.Stop(color: viewModel.readerCanvasPrimaryColor.opacity(0), location: 0),
                        Gradient.Stop(color: viewModel.readerCanvasPrimaryColor, location: 0.5),
                        Gradient.Stop(color: viewModel.readerCanvasPrimaryColor, location: 1)
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .ignoresSafeArea(.container, edges: .bottom)
            }
        }
    }

    private var upperBar: some View {
        let columnLeading = max(0, (width - BibleReaderView.contentMaximumWidth - 2 * BibleReaderView.contentHorizontalPadding) / 2)
        let leading = max(columnLeading + Self.leadingPadding, cornerInsets.leading)
        let trailing = max(12, cornerInsets.trailing)
        let actionsWidth: CGFloat = layout.usesSystemToolbar ? 0 : (layout.upperAction == nil ? 44 : 96)
        return Group {
            if layout.placement == .bottomBar {
                upperActions
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.leading, leading)
                    .padding(.trailing, trailing)
            } else {
                let stacksActions = laysOutAudioButton && actionsWidth > 0 &&
                    width - leading - trailing - actionsWidth - audioWidth < 200
                let pickerWidth = width - leading - trailing - (stacksActions ? 0 : actionsWidth) - audioWidth - 8
                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 8) {
                        audioButton
                        ReaderNavigationPickers(
                            width: min(preferredPickerWidth, max(0, pickerWidth)),
                            includesArrows: !layout.usesSystemChapterNavigation,
                            fillsAvailableWidth: true,
                            compactAlignment: .leading,
                            compactLeadingPadding: max(0, columnLeading + BibleReaderView.contentHorizontalPadding - leading)
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if !layout.usesSystemToolbar && !stacksActions {
                            upperActions
                        }
                    }
                    if stacksActions {
                        upperActions
                    }
                }
                .padding(.leading, leading)
                .padding(.trailing, trailing)
            }
        }
    }

    private var lowerBar: some View {
        HStack(spacing: 8) {
            audioButton
            if laysOutExpandedChrome, let action = layout.primaryAction, !laysOutAudioButton {
                ReaderNavigationActionButton(action: action)
                    .modifier(ReaderNavigationCapsule())
                    .modifier(ChromeVisibility(isVisible: viewModel.showChrome && !audio.showsLyrics))
            }
            ReaderNavigationPickers(
                width: min(width, Self.bottomBarMaximumWidth) - 24
                    - (layout.primaryAction == nil || laysOutAudioButton ? 0 : 52) - audioWidth,
                includesArrows: !layout.usesSystemChapterNavigation
            )
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: Self.bottomBarMaximumWidth)
        .frame(maxWidth: .infinity)
    }

    /// Keeps the safe-area inset stable on systems where scroll tracking cannot observe inset changes.
    private var laysOutExpandedChrome: Bool {
        if #available(iOS 18.0, macOS 15.0, tvOS 18.0, *) {
            viewModel.showChrome
        } else {
            true
        }
    }

    private var laysOutAudioButton: Bool {
        laysOutExpandedChrome && audio.isAvailable(for: viewModel.audioReference)
    }

    private var showsAudioDrawerControls: Bool {
        usesAudioDrawer && audio.hasOpenedAudio
    }

    private var audioWidth: CGFloat {
        laysOutAudioButton ? (showsAudioDrawerControls && audio.isPlaying ? 96 : 52) : 0
    }

    @ViewBuilder
    private var audioButton: some View {
        if laysOutAudioButton {
            ReaderAudioToolbarButton(showsDrawerControls: showsAudioDrawerControls)
                .modifier(ChromeVisibility(isVisible: viewModel.showChrome && !audio.showsLyrics))
        }
    }

    private var upperActions: some View {
        HStack(spacing: 8) {
            if let action = layout.upperAction {
                ReaderNavigationActionButton(action: action)
            } else if layout.primaryAction == .search && (laysOutAudioButton || (usesAudioDrawer && audio.showsDrawer)) {
                ReaderNavigationActionButton(action: .search)
            }
            BibleReaderHeaderMenuView(actions: layout.menuActions)
        }
        .modifier(ChromeVisibility(isVisible: viewModel.showChrome && !audio.showsLyrics))
    }

}

private struct ChromeVisibility: ViewModifier {
    let isVisible: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .allowsHitTesting(isVisible)
            .accessibilityHidden(!isVisible)
    }
}
