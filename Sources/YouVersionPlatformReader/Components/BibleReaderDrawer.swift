import SwiftUI
import YouVersionPlatformCore
import YouVersionPlatformUI

struct BibleReaderDrawer: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    var actions: [BibleReaderVerseAction] = [.highlight, .save, .copy, .share]

    var body: some View {
        VStack {
            Divider()
            Rectangle()
                .frame(width: 30, height: 2)
                .padding(.top, 4)
                .padding(.bottom, 8)
            DrawerActionRow {
                HStack {
                    ForEach(actions) { action in
                        switch action.kind {
                        case .highlight:
                            highlightColorButtons
                        case .save:
                            SaveButton()
                        case .copy:
#if !os(tvOS)
                            drawerButton(image: Image(systemName: "square.on.square"), text: .localized("copy")) {
                                viewModel.handleVerseActionCopy()
                            }
#endif
                        case .share:
#if !os(tvOS)
                            if let (url, title) = viewModel.shareableURLAndTitleForSelection {
                                ShareLink(item: url, message: Text(title)) {
                                    VerseActionLabel(image: VerseActionIcon(image: Image(systemName: "square.and.arrow.up")), title: Text(String.localized("share")))
                                }
                            }
#endif
                        case .custom:
                            if let title = action.title, let image = action.image {
                                Button {
                                    let references = BibleReference.referencesByMerging(references: Array(viewModel.selectedVerses).sorted())
                                    viewModel.removeVerseSelection()
                                    action.action?(references)
                                } label: {
                                    VerseActionLabel(image: image, title: Text(title))
                                }
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 24)
            }
            .padding(.bottom, 32)
        }
        .foregroundStyle(viewModel.readerTextMutedColor)
        .background(viewModel.readerCanvasPrimaryColor)
    }

    private var highlightColorButtons: some View {
        let palette = BibleReaderHighlightColors.palette
        let selectedHexes = viewModel.highlightHexesOnSelectedVerses
            .filter { Color.rgbValue(fromHex: $0) != nil }
            .sorted { (palette.firstIndex(of: $0) ?? .max, $0) < (palette.firstIndex(of: $1) ?? .max, $1) }
        let availableHexes = palette.filter { !viewModel.isColorPresentOnAllSelectedVerses(hex: $0) }
        return BibleReaderHighlightColors(
            selectedHexes: selectedHexes, availableHexes: availableHexes,
            onRemove: { viewModel.removeVerseColor(hex: $0) },
            onAdd: { viewModel.addVerseColor(Color(hex: $0)) }
        )
    }

    private func drawerButton(image: Image, text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VerseActionLabel(image: VerseActionIcon(image: image), title: Text(text))
        }
    }
}

private struct DrawerActionRow<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            content
            ScrollView(.horizontal, showsIndicators: false) {
                content
            }
        }
    }
}

private struct SaveButton: View {
    @Environment(BibleReaderViewModel.self) private var viewModel

    var body: some View {
        let count = viewModel.savedNotesOnSelectedVerses.count
        Button {
            viewModel.startNote()
        } label: {
            VerseActionLabel(
                image: VerseActionIcon(image: Image(decorative: "bookmark", bundle: .YouVersionUIBundle), badgeCount: count),
                title: Text(NoteStrings.save)
            )
        }
        .accessibilityLabel(NoteStrings.save)
        .accessibilityValue(count > 0 ? "\(NoteStrings.previouslySaved) \(count.formatted())" : "")
    }
}

private struct VerseActionLabel<Icon: View>: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    let image: Icon
    let title: Text

    var body: some View {
        VStack(spacing: 0) {
            image
                .padding(.bottom, 6)
            title
        }
        .padding(.horizontal, 12)
        .frame(minWidth: 44, minHeight: 55)
        .background(viewModel.readerSurfaceTertiaryColor, in: RoundedRectangle(cornerRadius: 12))
        .foregroundStyle(viewModel.readerTextPrimaryColor)
        .font(YouVersionFonts.labelMedium)
        .contentShape(Rectangle())
    }
}

struct VerseActionIcon: View {
    @Environment(BibleReaderViewModel.self) private var viewModel
    let image: Image
    var badgeCount = 0

    var body: some View {
        image
            .resizable()
            .scaledToFit()
            .frame(width: 20, height: 20)
            .overlay(alignment: .top) {
                if badgeCount > 0 {
                    HStack(spacing: 0) {
                        badge.hidden()
                        badge
                    }
                    .offset(y: -7.5)
                }
            }
    }

    private var badge: some View {
        Text(badgeCount.formatted())
            .font(YouVersionFonts.labelSmall.monospacedDigit())
            .padding(.horizontal, 4)
            .frame(minWidth: 16, minHeight: 16)
            .foregroundStyle(viewModel.readerTextInvertedColor)
            .background(viewModel.readerButtonContrastColor, in: Capsule())
            .padding(1.5)
            .background(viewModel.readerSurfaceTertiaryColor, in: Capsule())
            .fixedSize()
    }
}

#Preview {
    BibleReaderDrawer()
        .environment(BibleReaderViewModel.preview)
}
