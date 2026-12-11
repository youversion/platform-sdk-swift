import SwiftUI
import YouVersionPlatformCore

public struct BibleTextView: View {

    public typealias VerseTapAction = (BibleReference, String, [BibleFootnote], String?) -> Void

    static let dimmedTextOpacity: CGFloat = 0.35
    static let focusAnimation: Animation = .easeInOut(duration: 0.5)

    let focusedReference: BibleReference?
    package let reference: BibleReference
    package let textOptions: BibleTextOptions
    private let onVerseTap: VerseTapAction?
    var verseIndicatorStyle: ((BibleReference) -> BibleVerseIndicatorStyle?)?
    var onVerseIndicatorSelected: ((BibleReference) -> Void)?
    var verseDecorationStyle: ((BibleReference) -> BibleVerseDecorationStyle?)?
    private let placeholder: ((BibleTextLoadingPhase) -> AnyView)?
    private let providedBlocks: [BibleTextBlock]?
    private let sourceHTML: String?
    private let trimsTrailingParagraphSpacing: Bool
    @State private var isVersionRightToLeft = false
    @State private var blocks: [BibleTextBlock]
    @State private var loadingPhase: BibleTextLoadingPhase?
    @Binding var selectedVerses: Set<BibleReference>
    @Environment(\.colorScheme) private var colorScheme
    
    private static let longBlockCharacterThreshold = 2000
    private static let maximumVersesPerBlock = 10

    var ourHighlights: [BibleHighlight] {
        BibleHighlightsCache.shared.highlights(overlapping: reference)
    }

    public init(
        _ reference: BibleReference,
        textOptions: BibleTextOptions? = nil,
        onVerseTap: VerseTapAction? = nil
    ) {
        self.reference = reference
        self.textOptions = textOptions ?? BibleTextOptions()
        self.onVerseTap = onVerseTap
        self._selectedVerses = .constant([])
        self.focusedReference = nil
        self.placeholder = nil
        self.blocks = []
        self.providedBlocks = nil
        self.sourceHTML = nil
        self.trimsTrailingParagraphSpacing = false
    }

    public init(
        _ reference: BibleReference,
        textOptions: BibleTextOptions? = nil,
        selectedVerses: Binding<Set<BibleReference>>,
        onVerseTap: VerseTapAction? = nil,
        placeholder: ((BibleTextLoadingPhase) -> AnyView)? = nil,
        focusedReference: BibleReference? = nil
    ) {
        self.reference = reference
        self.textOptions = textOptions ?? BibleTextOptions()
        self._selectedVerses = selectedVerses
        self.focusedReference = focusedReference
        self.onVerseTap = onVerseTap
        self.placeholder = placeholder
        self.blocks = []
        self.providedBlocks = nil
        self.sourceHTML = nil
        self.trimsTrailingParagraphSpacing = false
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

    /// Renders a range from an already loaded chapter without padding after the final paragraph.
    package init(chapter: BibleTextNode, reference: BibleReference, textOptions: BibleTextOptions) {
        let blocks = Self.blocks(
            parsedFrom: chapter, reference: reference, textOptions: textOptions, renderVerseNumbers: textOptions.renderVerseNumbers
        )
        self.init(reference, blocks: Self.blocksForDisplay(blocks), textOptions: textOptions, trimsTrailingParagraphSpacing: true)
    }

    private init(
        _ reference: BibleReference,
        blocks: [BibleTextBlock] = [],
        textOptions: BibleTextOptions? = nil,
        onVerseTap: VerseTapAction? = nil,
        sourceHTML: String? = nil,
        trimsTrailingParagraphSpacing: Bool = false
    ) {
        self.reference = reference
        self.textOptions = textOptions ?? BibleTextOptions()
        self.onVerseTap = onVerseTap
        self._selectedVerses = .constant([])
        self.focusedReference = nil
        self.placeholder = nil
        self.blocks = blocks
        self.providedBlocks = blocks
        self.sourceHTML = sourceHTML
        self.trimsTrailingParagraphSpacing = trimsTrailingParagraphSpacing
    }

    var suppliedBlocks: [BibleTextBlock]? {
        if let sourceHTML, verseIndicatorStyle != nil && textOptions.renderVerseNumbers {
            return Self.blocks(
                parsedFrom: sourceHTML, reference: reference, textOptions: textOptions, renderVerseNumbers: true
            )
        }
        return providedBlocks
    }

    var versionLayoutDirection: LayoutDirection {
        isVersionRightToLeft ? .rightToLeft : .leftToRight
    }

    /// Returns Bible text with customizable verse numbers and a separate indicator tap action.
    ///
    /// Return nil from `style` to use the standard verse number and verse-tap behavior for that reference.
    /// Keep `style` synchronous and side-effect free. Expanded targets use text-layout geometry on
    /// iOS 18 and later. On iOS 17, indicators use the inline number's link.
    public func withVerseIndicators(
        style: @escaping (BibleReference) -> BibleVerseIndicatorStyle?,
        onSelected: @escaping (BibleReference) -> Void
    ) -> BibleTextView {
        var copy = self
        copy.verseIndicatorStyle = style
        copy.onVerseIndicatorSelected = onSelected
        return copy
    }

    /// Returns Bible text that draws a decoration on or beside whole verses.
    ///
    /// Return nil from `style` to leave a verse undecorated. Keep `style` synchronous and side-effect free.
    /// On iOS 18 and later, decorations are drawn behind the text from text-layout geometry, and they do not
    /// change text layout, verse taps, selection, or highlights. The leading styles draw in the margin
    /// before the text, so leave room for them. On iOS 17, the text is unchanged.
    public func withVerseDecorations(style: @escaping (BibleReference) -> BibleVerseDecorationStyle?) -> BibleTextView {
        var copy = self
        copy.verseDecorationStyle = style
        return copy
    }

    private static func blocks(
        parsedFrom html: String,
        reference: BibleReference,
        textOptions: BibleTextOptions,
        renderVerseNumbers: Bool = false
    ) -> [BibleTextBlock] {
        guard let node = try? BibleTextNode(html: html), !node.children.isEmpty else {
            return []
        }
        return blocks(parsedFrom: node, reference: reference, textOptions: textOptions, renderVerseNumbers: renderVerseNumbers)
    }

    private static func blocks(
        parsedFrom node: BibleTextNode,
        reference: BibleReference,
        textOptions: BibleTextOptions,
        renderVerseNumbers: Bool
    ) -> [BibleTextBlock] {
        BibleVersionRendering.textBlocks(
            parsedFrom: node,
            reference: reference,
            renderHeadlines: false,
            renderVerseNumbers: renderVerseNumbers,
            footnotesMode: textOptions.footnoteMode,
            footnoteMarker: textOptions.footnoteMarker,
            textColor: textOptions.textColor ?? Color.primary,
            verseNumColor: textOptions.verseNumberColor ?? Color.secondary,
            wocColor: textOptions.wordsOfChristColor,
            fonts: BibleTextFonts(familyName: textOptions.fontFamily, baseSize: textOptions.fontSize)
        )
    }

    public var body: some View {
        blockStack
        .highlightLayer(
            textOptions: textOptions,
            lineSpacing: fontRelativeLineSpacing(textOptions: textOptions),
            focusedReference: focusedReference,
            hasIndicators: verseIndicatorStyle != nil,
            hasDecorations: verseDecorationStyle != nil
        )
        .modifier(IndicatorHitTargets(onSelected: onVerseIndicatorSelected))
        .preference(key: ChapterScrollAnchorsKey.self, value: chapterScrollAnchors)
        .environment(\.layoutDirection, versionLayoutDirection)
        .environment(\.openURL, OpenURLAction(handler: { url in
            if url.scheme == Self.indicatorLinkScheme,
               let host = url.host, let versionId = Int(host),
               let reference = BibleReference.unvalidatedReference(with: url.lastPathComponent, versionId: versionId) {
                onVerseIndicatorSelected?(reference)
            } else if let reference = parseReference(url: url) {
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
            wordsOfChristColor: textOptions.wordsOfChristColor,
            sourceHTML: sourceHTML,
            hasIndicatorStyle: verseIndicatorStyle != nil
        )) {
            await loadBlocks()
        }
        .task(id: reference) {
            if YouVersionAPI.isSignedIn && YouVersionPlatformConfiguration.hasPermission("highlights") {
                BibleHighlightsViewModel.shared.ensureHighlightsForChapterLoaded(reference)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: YouVersionPlatformConfiguration.authDataDidChangeNotification)) { _ in
            if YouVersionAPI.isSignedIn && YouVersionPlatformConfiguration.hasPermission("highlights") {
                BibleHighlightsViewModel.shared.ensureHighlightsForChapterLoaded(reference, forceReload: true)
            }
        }
    }

    private var blockStack: some View {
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
                    view(
                        for: block, textOptions: textOptions,
                        ignoreMarginTop: index == 0,
                        ignoreMarginBottom: trimsTrailingParagraphSpacing && index == blocks.count - 1,
                        previousMarginBottom: previousMarginBottom, darkMode: colorScheme == .dark
                    )
                }
            }
        }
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
        guard url.scheme == BibleVersionRendering.LinkSchemes.reference.rawValue || url.scheme == BibleVersionRendering.LinkSchemes.footnote.rawValue,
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
            if let suppliedBlocks {
                blocks = Self.blocksForDisplay(suppliedBlocks)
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
                    Text(String.localized("versionUnavailableAutoSelectedMessage"))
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
        let wordsOfChristColor: Color
        let sourceHTML: String?
        let hasIndicatorStyle: Bool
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

    @usableFromInline static var defaultWordsOfChristColor: Color {
        Color("wordsOfChrist", bundle: .module)
    }

    public init(fontFamily: String = "Times New Roman",
                fontSize: CGFloat = 16,
                lineSpacing: CGFloat? = nil,
                paragraphSpacing: CGFloat? = nil,
                textColor: Color? = nil,
                verseNumberColor: Color? = nil,
                wordsOfChristColor: Color = defaultWordsOfChristColor,
                renderHeadlines: Bool = true,
                renderVerseNumbers: Bool = true,
                footnoteMode: BibleTextFootnoteMode = .none,
                footnoteMarker: BibleAttributedString? = nil,
                verseSelectionStyle: VerseSelectionStyle = .solid) {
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
    }

    @available(*, deprecated, renamed: "verseNumberColor")
    public var verseNumColor: Color? { verseNumberColor }

    @available(*, deprecated, renamed: "wordsOfChristColor")
    public var wocColor: Color { wordsOfChristColor }

    @available(*, deprecated, message: "Use init(... verseNumberColor: ..., wordsOfChristColor: ...) instead.")
    @_disfavoredOverload
    public init(fontFamily: String = "Times New Roman",
                fontSize: CGFloat = 16,
                lineSpacing: CGFloat? = nil,
                paragraphSpacing: CGFloat? = nil,
                textColor: Color? = nil,
                verseNumColor: Color? = nil,
                wocColor: Color = defaultWordsOfChristColor,
                renderHeadlines: Bool = true,
                renderVerseNumbers: Bool = true,
                footnoteMode: BibleTextFootnoteMode = .none,
                footnoteMarker: BibleAttributedString? = nil,
                verseSelectionStyle: VerseSelectionStyle = .solid) {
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
            verseSelectionStyle: verseSelectionStyle
        )
    }
}

public enum BibleTextLoadingPhase {
    case inactive
    case loading
    case failed
    case notPermitted
}
