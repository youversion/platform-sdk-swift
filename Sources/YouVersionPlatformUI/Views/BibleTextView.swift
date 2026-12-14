import SwiftUI
import YouVersionPlatformCore

public struct BibleTextView: View {

    public typealias VerseTapAction = (BibleReference, String, [BibleFootnote], String?) -> Void

    static let dimmedTextOpacity: CGFloat = 0.35
    static let focusAnimation: Animation = .easeInOut(duration: 0.5)

    let focusedReference: BibleReference?
    private let reference: BibleReference
    private let textOptions: BibleTextOptions
    private let onVerseTap: VerseTapAction?
    private let onCollectibleTap: ((String) -> Void)?
    private let onAnchorsChanged: (([Int]) -> Void)?
    let audioActiveVerse: Int?
    private let placeholder: ((BibleTextLoadingPhase) -> AnyView)?
    private let providedBlocks: [BibleTextBlock]?
    private let sourceHTML: String?
    @State private var isVersionRightToLeft = false
    @State private var blocks: [BibleTextBlock]
    @State private var loadingPhase: BibleTextLoadingPhase?
    // swiftlint:disable:next private_swiftui_state
    @State var noteIndicatedUSFMs: Set<String> = []
    @Binding var selectedVerses: Set<BibleReference>
    @Environment(\.colorScheme) private var colorScheme
    
    private static let longBlockCharacterThreshold = 2000
    private static let maximumVersesPerBlock = 10

    var ourHighlights: [BibleHighlight] {
        BibleHighlightsCache.shared.highlights(overlapping: reference)
    }

    var ourTermHighlights: [BibleTermHighlight] {
        BibleTermHighlightsCache.shared.termHighlights(overlapping: reference)
    }

    public init(
        _ reference: BibleReference,
        textOptions: BibleTextOptions? = nil,
        onVerseTap: VerseTapAction? = nil
    ) {
        self.reference = reference
        self.textOptions = textOptions ?? BibleTextOptions()
        self.onVerseTap = onVerseTap
        self.onCollectibleTap = nil
        self.onAnchorsChanged = nil
        self.audioActiveVerse = nil
        self._selectedVerses = .constant([])
        self.focusedReference = nil
        self.placeholder = nil
        self.blocks = []
        self.providedBlocks = nil
        self.sourceHTML = nil
    }

    public init(
        _ reference: BibleReference,
        textOptions: BibleTextOptions? = nil,
        selectedVerses: Binding<Set<BibleReference>>,
        onVerseTap: VerseTapAction? = nil,
        onCollectibleTap: ((String) -> Void)? = nil,
        onAnchorsChanged: (([Int]) -> Void)? = nil,
        audioActiveVerse: Int? = nil,
        placeholder: ((BibleTextLoadingPhase) -> AnyView)? = nil,
        focusedReference: BibleReference? = nil
    ) {
        self.reference = reference
        self.textOptions = textOptions ?? BibleTextOptions()
        self._selectedVerses = selectedVerses
        self.focusedReference = focusedReference
        self.onVerseTap = onVerseTap
        self.onCollectibleTap = onCollectibleTap
        self.onAnchorsChanged = onAnchorsChanged
        self.audioActiveVerse = audioActiveVerse
        self.placeholder = placeholder
        self.blocks = []
        self.providedBlocks = nil
        self.sourceHTML = nil
    }

    /// Renders Bible text from a pre-parsed HTML string.
    ///
    /// The HTML is parsed synchronously at init time. The view re-parses and
    /// re-renders when `html`, `reference`, or any text-style input changes.
    public init(
        html: String,
        reference: BibleReference,
        textOptions: BibleTextOptions = BibleTextOptions(),
        onVerseTap: VerseTapAction? = nil
    ) {
        let blocks = Self.blocks(parsedFrom: html, reference: reference, textOptions: textOptions)
        self.init(reference, blocks: blocks, textOptions: textOptions, onVerseTap: onVerseTap, sourceHTML: html)
    }

    private init(
        _ reference: BibleReference,
        blocks: [BibleTextBlock] = [],
        textOptions: BibleTextOptions? = nil,
        onVerseTap: VerseTapAction? = nil,
        sourceHTML: String? = nil
    ) {
        self.reference = reference
        self.textOptions = textOptions ?? BibleTextOptions()
        self.onVerseTap = onVerseTap
        self.onCollectibleTap = nil
        self.onAnchorsChanged = nil
        self.audioActiveVerse = nil
        self._selectedVerses = .constant([])
        self.focusedReference = nil
        self.placeholder = nil
        self.blocks = blocks
        self.providedBlocks = blocks
        self.sourceHTML = sourceHTML
    }

    private static func blocks(
        parsedFrom html: String,
        reference: BibleReference,
        textOptions: BibleTextOptions
    ) -> [BibleTextBlock] {
        guard let node = try? BibleTextNode(html: html), !node.children.isEmpty else {
            return []
        }
        return BibleVersionRendering.textBlocks(
            parsedFrom: node,
            reference: reference,
            renderHeadlines: false,
            renderVerseNumbers: false,
            footnotesMode: textOptions.footnoteMode,
            footnoteMarker: textOptions.footnoteMarker,
            textColor: textOptions.textColor ?? Color.primary,
            verseNumColor: textOptions.verseNumberColor ?? Color.secondary,
            wocColor: textOptions.wordsOfChristColor,
            fonts: BibleTextFonts(familyName: textOptions.fontFamily, baseSize: textOptions.fontSize)
        )
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let phase = loadingPhase {
                if let placeholder {
                    placeholder(phase)
                } else {
                    standardPlaceholder(phase: phase)
                }
            } else {
                ForEach(Array(blocks.enumerated()), id: \.element.id) { index, block in
                    let previousMarginBottom = index == 0 ? 0.0 : blocks[index - 1].marginBottom
                    view(for: block, textOptions: textOptions, ignoreMarginTop: index == 0, previousMarginBottom: previousMarginBottom, darkMode: colorScheme == .dark)
                        .overlay(alignment: .leading) {
                            if #available(iOS 18, *) {
                                EmptyView()
                            } else if blockContainsAudioActiveVerse(blockIndex: index),
                                      let color = textOptions.audioActiveIndicatorColor {
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(color)
                                    .frame(width: 3)
                                    .padding(.leading, -12)
                            }
                        }
                        .id(block.verseAnchorId ?? "block-\(block.id)")
                }
            }
        }
        .preference(key: ChapterScrollAnchorsKey.self, value: chapterScrollAnchors)
        .preference(key: VerseAnchorsPreferenceKey.self, value: blocks.compactMap(\.startVerse).sorted())
        .preference(key: ChapterVerseWordCountKey.self, value: Self.verseWordCount(of: blocks, loadingPhase: loadingPhase))
        .onChange(of: blocks.count) {
            let anchors = blocks.compactMap(\.startVerse).sorted()
            onAnchorsChanged?(anchors)
        }
        .onAppear {
            let anchors = blocks.compactMap(\.startVerse).sorted()
            if !anchors.isEmpty {
                onAnchorsChanged?(anchors)
            }
        }
        .environment(\.layoutDirection, isVersionRightToLeft ? .rightToLeft : .leftToRight)
        .environment(\.openURL, OpenURLAction(handler: { url in
            if let collectibleID = BibleVersionRendering.collectibleID(from: url) {
                onCollectibleTap?(collectibleID)
                return .handled
            }
            if let reference = parseReference(url: url) {
                let footnodeId = url.fragment()
                let footnotes = footnotesFor(reference: reference)
                onVerseTap?(reference, url.scheme ?? BibleVersionRendering.LinkSchemes.reference.rawValue, footnotes, footnodeId)
            }
            return .handled
        }))
        .task(id: LoadKey(
            reference: reference,
            fontSize: textOptions.fontSize,
            fontFamily: textOptions.fontFamily,
            textColor: textOptions.textColor,
            sourceHTML: sourceHTML
        )) {
            await loadBlocks()
        }
        .task(id: reference) {
            // if YouVersionAPI.isSignedIn && YouVersionPlatformConfiguration.hasPermission("highlights") {
            BibleHighlightsViewModel.shared.ensureHighlightsForChapterLoaded(reference)
            noteIndicatedUSFMs = BibleNoteIndicatorsCache.shared.indicatedUSFMs
            // }
        }
        .onChange(of: BibleNoteIndicatorsCache.shared.indicatedUSFMs) { _, newValue in
            noteIndicatedUSFMs = newValue
        }
        .onReceive(NotificationCenter.default.publisher(for: YouVersionPlatformConfiguration.authStateDidChangeNotification)) { _ in
            if YouVersionAPI.isSignedIn && YouVersionPlatformConfiguration.hasPermission("highlights") {
                BibleHighlightsViewModel.shared.ensureHighlightsForChapterLoaded(reference, forceReload: true)
            }
        }
    }

    /// The verse-text words on screen: none while a placeholder replaces the
    /// blocks, which may still belong to the previous passage.
    static func verseWordCount(of blocks: [BibleTextBlock], loadingPhase: BibleTextLoadingPhase?) -> Int {
        guard loadingPhase == nil else {
            return 0
        }
        return blocks.reduce(0) { $0 + $1.verseWordCount }
    }

    /// The scroll anchors for the rendered chapter, or nil until blocks exist.
    private var chapterScrollAnchors: ChapterScrollAnchors? {
        guard let firstBlock = blocks.first else {
            return nil
        }
        return ChapterScrollAnchors(
            chapter: firstBlock.chapter,
            blockFirstVerses: blocks.compactMap(\.firstVerse)
        )
    }

    private func footnotesFor(reference: BibleReference) -> [BibleFootnote] {
        blocks.flatMap(\.footnotes).filter { $0.reference == reference }
    }

    private func parseReference(url: URL) -> BibleReference? {
        guard url.scheme == BibleVersionRendering.LinkSchemes.reference.rawValue
           || url.scheme == BibleVersionRendering.LinkSchemes.footnote.rawValue
           || url.scheme == BibleVersionRendering.LinkSchemes.noteIndicator.rawValue,
              let host = url.host,
              let versionId = Int(host) else {
            return nil
        }
        guard url.pathComponents.count > 1,
              let parts = url.pathComponents.last?.split(separator: "."),
              parts.count == 3 else {
            return nil
        }
        let book = String(parts[0])
        if let chapter = Int(parts[1]),
           let verse = Int(parts[2]) {
            return BibleReference(versionId: versionId, bookId: book, chapter: chapter, verse: verse)
        }
        return nil
    }

    private func blockContainsAudioActiveVerse(blockIndex: Int) -> Bool {
        guard let audioActiveVerse,
              let blockStart = blocks[blockIndex].startVerse else {
            return false
        }
        let nextBlockStart = blocks.dropFirst(blockIndex + 1)
            .compactMap(\.startVerse)
            .first
        if let nextStart = nextBlockStart {
            return audioActiveVerse >= blockStart && audioActiveVerse < nextStart
        }
        return audioActiveVerse >= blockStart
    }

    private func updateVersionTextDirection() async {
        if let version = try? await BibleVersionRepository.shared.version(withId: reference.versionId) {
            isVersionRightToLeft = version.isRightToLeft
        } else {
            isVersionRightToLeft = false  // probably cannot happen: we will have the version object available to us
        }
    }

    private func loadBlocks() async {
        // Only enter the loading phase for the network path. The html: init
        // pre-parses blocks synchronously at init time, so rendering them
        // immediately on first frame avoids a placeholder flash while
        // updateVersionTextDirection() does its async lookup.
        if providedBlocks == nil {
            loadingPhase = .loading
        }
        do {
            if let providedBlocks {
                blocks = Self.blocksForDisplay(providedBlocks)
                await updateVersionTextDirection()
                loadingPhase = nil  // meaning, we've succeeded
            } else if let blocks = try await BibleVersionRendering.textBlocks(
                reference: reference,
                renderHeadlines: textOptions.renderHeadlines,
                renderVerseNumbers: textOptions.renderVerseNumbers,
                footnotesMode: textOptions.footnoteMode,
                footnoteMarker: textOptions.footnoteMarker,
                textColor: textOptions.textColor ?? Color.primary,
                verseNumColor: textOptions.verseNumberColor ?? Color.secondary,
                wocColor: textOptions.wordsOfChristColor,
                fonts: BibleTextFonts(familyName: textOptions.fontFamily, baseSize: textOptions.fontSize)
            ) {
                self.blocks = Self.blocksForDisplay(blocks)
                await updateVersionTextDirection()
                loadingPhase = nil  // meaning, we've succeeded
            } else {
                loadingPhase = .failed
            }
        } catch YouVersionAPIError.notPermitted {
            loadingPhase = .notPermitted
        } catch is CancellationError {
            loadingPhase = .inactive
        } catch let err {
            YouVersionPlatformLogger.error("loadBlocks unexpected error: \(err)", category: "BibleText")
            loadingPhase = .failed
        }
    }

    /// When blocks is a single overly-large block, splits it into multiple smaller blocks.
    /// This works around an memory allocation bug in iOS's textRenderer() implementation.
    static func blocksForDisplay(
        _ blocks: [BibleTextBlock],
        longBlockCharacterThreshold: Int = Self.longBlockCharacterThreshold,
        maximumVerseCount: Int = Self.maximumVersesPerBlock
    ) -> [BibleTextBlock] {
        guard blocks.count == 1,
              let block = blocks.first,
              block.rows.isEmpty,
              block.text.asAttributedString.characters.count > longBlockCharacterThreshold else {
            return blocks
        }
        return block.split(maximumVerseCount: maximumVerseCount)
    }

    @available(*, deprecated, renamed: "init(html:reference:textOptions:onVerseTap:)")
    public static func viewFromHtml(
        html: String,
        reference: BibleReference,
        textOptions: BibleTextOptions,
        onVerseTap: VerseTapAction? = nil
    ) -> (some View)? {
        BibleTextView(html: html, reference: reference, textOptions: textOptions, onVerseTap: onVerseTap)
    }

    @available(*, deprecated, message: "Prefetch blocks with BibleVersionRendering.textBlocks(reference:fonts:) and construct BibleTextView directly. This API will be removed in a future major version.")
    public static func viewWithPrefetchedData(
        reference: BibleReference,
        fontFamily: String = "Times New Roman",
        fontSize: CGFloat = 16
    ) async -> (some View)? {
        guard let blocks = try? await BibleVersionRendering.textBlocks(
            reference: reference,
            fonts: BibleTextFonts(familyName: fontFamily, baseSize: fontSize)
        ) else {
            return nil as BibleTextView?
        }
        return BibleTextView(reference, blocks: blocks)
    }

    // TODO: debug why this is necessary. Text objects should get it right automatically.
    func flipAlignmentIfNecessary(_ alignment: TextAlignment) -> TextAlignment {
        if isVersionRightToLeft {
            if alignment == .center {
                return alignment
            }
            return alignment == .trailing ? .leading : .trailing
        } else {
            return alignment
        }
    }

    @ViewBuilder
    private func standardPlaceholder(phase: BibleTextLoadingPhase) -> some View {
        Group {
            switch phase {
            case .inactive:
                EmptyView()
            case .loading:
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
            case .notPermitted:
                HStack {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .padding()
                    Text(String.localized("bibleText.unavailableVersion"))
                }
            case .failed:
                HStack {
                    Image(systemName: "wifi.slash")
                        .padding()
                    Text(String.localized("bibleText.connectionIssue"))
                }
            }
        }
        .frame(height: 80)
    }

    private struct LoadKey: Hashable {
        let reference: BibleReference
        let fontSize: CGFloat
        let fontFamily: String
        let textColor: Color?
        let sourceHTML: String?
    }

}

public struct BibleTextOptions {
    public let fontFamily: String
    public let fontSize: CGFloat
    public let lineSpacing: CGFloat?
    public let paragraphSpacing: CGFloat?
    public let textColor: Color?
    public let verseNumberColor: Color?
    public let wordsOfChristColor: Color
    public let renderHeadlines: Bool
    public let renderVerseNumbers: Bool
    public let footnoteMode: BibleTextFootnoteMode
    public let footnoteMarker: BibleAttributedString?
    public let verseSelectionStyle: VerseSelectionStyle
    public let noteIndicatorBoxColor: Color?
    public let noteIndicatorBoxHighlightColor: Color?
    public let audioActiveIndicatorColor: Color?

    public init(
        fontFamily: String = "Times New Roman",
        fontSize: CGFloat = 16,
        lineSpacing: CGFloat? = nil,
        paragraphSpacing: CGFloat? = nil,
        textColor: Color? = nil,
        verseNumberColor: Color? = nil,
        wordsOfChristColor: Color = Color(red: 1, green: 0x3d / 255.0, blue: 0x4d / 255.0),   // YouVersion red. F04C59 in dark mode.
        renderHeadlines: Bool = true,
        renderVerseNumbers: Bool = true,
        footnoteMode: BibleTextFootnoteMode = .none,
        footnoteMarker: BibleAttributedString? = nil,
        verseSelectionStyle: VerseSelectionStyle = .solid,
        noteIndicatorBoxColor: Color? = nil,
        noteIndicatorBoxHighlightColor: Color? = nil,
        audioActiveIndicatorColor: Color? = nil
    ) {
        self.fontFamily = fontFamily
        self.fontSize = fontSize
        self.lineSpacing = lineSpacing
        self.paragraphSpacing = paragraphSpacing
        self.textColor = textColor
        self.verseNumberColor = verseNumberColor
        self.wordsOfChristColor = wordsOfChristColor
        self.renderHeadlines = renderHeadlines
        self.renderVerseNumbers = renderVerseNumbers
        self.footnoteMode = footnoteMode
        self.footnoteMarker = footnoteMarker
        self.verseSelectionStyle = verseSelectionStyle
        self.noteIndicatorBoxColor = noteIndicatorBoxColor
        self.noteIndicatorBoxHighlightColor = noteIndicatorBoxHighlightColor
        self.audioActiveIndicatorColor = audioActiveIndicatorColor
    }

    @available(*, deprecated, renamed: "verseNumberColor")
    public var verseNumColor: Color? { verseNumberColor }

    @available(*, deprecated, renamed: "wordsOfChristColor")
    public var wocColor: Color { wordsOfChristColor }

    @available(*, deprecated, message: "Use init(... verseNumberColor: ..., wordsOfChristColor: ...) instead.")
    @_disfavoredOverload
    public init(
        fontFamily: String = "Times New Roman",
        fontSize: CGFloat = 16,
        lineSpacing: CGFloat? = nil,
        paragraphSpacing: CGFloat? = nil,
        textColor: Color? = nil,
        verseNumColor: Color? = nil,
        wocColor: Color = Color(red: 1, green: 0x3d / 255.0, blue: 0x4d / 255.0),
        renderHeadlines: Bool = true,
        renderVerseNumbers: Bool = true,
        footnoteMode: BibleTextFootnoteMode = .none,
        footnoteMarker: BibleAttributedString? = nil,
        verseSelectionStyle: VerseSelectionStyle = .solid,
        noteIndicatorBoxColor: Color? = nil,
        noteIndicatorBoxHighlightColor: Color? = nil,
        audioActiveIndicatorColor: Color? = nil
    ) {
        self.init(
            fontFamily: fontFamily,
            fontSize: fontSize,
            lineSpacing: lineSpacing,
            paragraphSpacing: paragraphSpacing,
            textColor: textColor,
            verseNumberColor: verseNumColor,
            wordsOfChristColor: wocColor,
            renderHeadlines: renderHeadlines,
            renderVerseNumbers: renderVerseNumbers,
            footnoteMode: footnoteMode,
            footnoteMarker: footnoteMarker,
            verseSelectionStyle: verseSelectionStyle,
            noteIndicatorBoxColor: noteIndicatorBoxColor,
            noteIndicatorBoxHighlightColor: noteIndicatorBoxHighlightColor,
            audioActiveIndicatorColor: audioActiveIndicatorColor
        )
    }
}

public enum BibleTextLoadingPhase {
    case inactive
    case loading
    case failed
    case notPermitted
}

/// The number of verse-text words the rendered chapter shows, or zero while it loads.
package struct ChapterVerseWordCountKey: PreferenceKey {
    package static var defaultValue: Int { 0 }

    package static func reduce(value: inout Int, nextValue: () -> Int) {
        value += nextValue()
    }
}

package struct VerseAnchorsPreferenceKey: PreferenceKey {
    package static var defaultValue: [Int] { [] }

    package static func reduce(value: inout [Int], nextValue: () -> [Int]) {
        value = nextValue()
    }
}
