import SwiftUI
import YouVersionPlatformCore

/// Actions participate in the host toolbar; chapter arrows join them on a vertical edge.
struct ReaderSystemToolbar: ToolbarContent {
    @Environment(BibleReaderViewModel.self) private var viewModel
    let layout: ReaderNavigationLayout
    let showsReaderActions: Bool

    var body: some ToolbarContent {
        if showsReaderActions {
            ToolbarItemGroup(placement: .primaryAction) {
                if layout.usesSystemChapterNavigation {
                    chapterNavigation
                }
                if layout.placement == .topBar && layout.showsPlayButton {
                    ReaderAudioToolbarButton()
                }
                ForEach(layout.actions, id: \.self) { action in
                    ReaderNavigationActionButton(action: action, isMenuItem: true)
                }
            }
#if compiler(>=6.4) && os(iOS)
            if #available(iOS 27.0, *) {
                ToolbarOverflowMenu {
                    menuItems
                }
            } else {
                fallbackMenu
            }
#else
            fallbackMenu
#endif
        }
    }

    private var fallbackMenu: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                menuItems
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .accessibilityLabel(String.localized("moreMenuAriaLabel"))
            .accessibilityIdentifier("readerMenuBtn")
        }
    }

    @ViewBuilder
    private var menuItems: some View {
        ForEach(layout.menuActions, id: \.self) { action in
            ReaderNavigationActionButton(action: action, isMenuItem: true)
        }
        ReaderMenuItems()
    }

    private var chapterNavigation: some View {
        ControlGroup {
            Button(action: viewModel.goToPreviousChapter) {
                Label(String.localized("previousChapterAriaLabel"), systemImage: "chevron.backward")
            }
            .accessibilityIdentifier("previousChapterBtn")
            .disabled(!viewModel.canNavigateChapter(isNext: false))
            Button(action: viewModel.goToNextChapter) {
                Label(String.localized("nextChapterAriaLabel"), systemImage: "chevron.forward")
            }
            .accessibilityIdentifier("nextChapterBtn")
            .disabled(!viewModel.canNavigateChapter(isNext: true))
        } label: {
            Label(chapterNavigationTitle, systemImage: "arrow.left.arrow.right")
        }
        .disabled(viewModel.version == nil)
    }

    private var chapterNavigationTitle: String {
        "\(String.localized("previousChapterAriaLabel")) / \(String.localized("nextChapterAriaLabel"))"
    }
}

/// Contributes items only when the host opts into system toolbar integration.
/// Visibility and minimization remain host-owned unless its stack is dedicated to the reader.
struct ReaderToolbarModifier: ViewModifier {
    let layout: ReaderNavigationLayout
    let showsReaderActions: Bool

    func body(content: Content) -> some View {
        Group {
            if layout.usesSystemToolbar {
                content.toolbar {
                    ReaderSystemToolbar(layout: layout, showsReaderActions: showsReaderActions)
                }
            } else {
                content
            }
        }
        .modifier(ReaderNavigationBarOwnershipModifier(layout: layout))
    }
}

/// Only a dedicated host stack grants permission to hide or pin the system navigation bar.
private struct ReaderNavigationBarOwnershipModifier: ViewModifier {
    let layout: ReaderNavigationLayout

    func body(content: Content) -> some View {
#if os(iOS)
        if layout.navigationStackUsage == .justForReader {
#if compiler(>=6.4)
            if #available(iOS 27.1, *), layout.usesSystemToolbar {
                content
                    .toolbarVisibility(.visible, for: .navigationBar)
                    .toolbarMinimizationBehavior(.never, for: .navigationBar)
            } else {
                content.toolbar(.hidden, for: .navigationBar)
            }
#else
            content.toolbar(.hidden, for: .navigationBar)
#endif
        } else {
            content
        }
#else
        content
#endif
    }
}
