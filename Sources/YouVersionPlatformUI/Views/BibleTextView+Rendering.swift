import SwiftUI
import YouVersionPlatformCore
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

extension BibleTextView {
    @ViewBuilder
    func view(
        for block: BibleTextBlock, textOptions: BibleTextOptions, ignoreMarginTop: Bool, ignoreMarginBottom: Bool,
        previousMarginBottom: CGFloat, darkMode: Bool
    ) -> some View {
        if block.rows.isEmpty {
            let textBlockView = emitTextBlock(
                block,
                textOptions: textOptions,
                ignoreMarginTop: ignoreMarginTop,
                ignoreMarginBottom: ignoreMarginBottom,
                previousMarginBottom: previousMarginBottom,
                darkMode: darkMode
            )
            let alignedView = aligned(textBlockView, for: block.alignment)
            if let firstVerse = block.firstVerse {
                alignedView.id(firstVerse)
            } else {
                alignedView
            }
        } else {
            emitTableRows(block.rows, textOptions: textOptions, darkMode: darkMode)
        }
    }

    @ViewBuilder
    private func aligned(_ view: some View, for alignment: TextAlignment) -> some View {
        if alignment == .leading {
            view
        } else {
            HStack {
                Spacer()
                view
                if alignment == .center {
                    Spacer()
                }
            }
        }
    }

    // This hack is necessary because AttributedString doesn't have a
    // ParagraphStyle or any other way to specify .firstLineHeadIndent.
    // NSAttributedString has paragraphStyle.firstLineHeadIndent which would be ideal.
    private func indentString(_ indent: Int) -> AttributedString {
        let nbsp = "\u{00a0}"
        return AttributedString(String(repeating: nbsp, count: min(max(indent * 3, 0), 24)))
    }

    // Custom text renderer which implements the custom way we want to underline
    // the selected verses.
    // Also, by using this TextRenderer we work around a SwiftUI bug in how
    // SwiftUI draws background colors for our verse numbers. Without having
    // this active, the area painted in the background color sometimes shifts
    // upwards according to the baseline offset. And/or partially shifts.
    struct BibleRenderer: TextRenderer, Animatable {
        let footnoteIcon: Image
        let verseSelectionStyle: VerseSelectionStyle
        let dimmedTextColor: Color
        var dimProgress: CGFloat // 0 = full color, 1 = fully dimmed.

        var animatableData: CGFloat {
            get { dimProgress }
            set { dimProgress = newValue }
        }

        init(
            verseSelectionStyle: VerseSelectionStyle = .solid,
            dimmedTextColor: Color = .primary,
            dimProgress: CGFloat = 0
        ) {
            footnoteIcon = Image("footnoteIcon", bundle: .YouVersionUIBundle)
            self.verseSelectionStyle = verseSelectionStyle
            self.dimmedTextColor = dimmedTextColor
            self.dimProgress = dimProgress
        }

        func draw(layout: Text.Layout, in context: inout GraphicsContext) {
            let footnoteImage = context.resolve(footnoteIcon)

            func footnoteIconRect(for runRect: CGRect) -> CGRect {
                let height = runRect.height
                return CGRect(
                    x: runRect.origin.x,
                    y: runRect.origin.y - (height / 4),
                    width: height,
                    height: height
                )
            }

            func drawFootnoteIcon(in context: inout GraphicsContext, iconRect: CGRect, color: Color) {
                context.drawLayer { layer in
                    layer.clipToLayer { mask in
                        mask.draw(footnoteImage, in: iconRect)
                    }
                    layer.fill(Path(iconRect), with: .color(color))
                }
            }

            func drawRun(_ run: Text.Layout.Run, lineRect: CGRect, in context: inout GraphicsContext, color: Color) {
                context.drawLayer { layer in
                    layer.clipToLayer { mask in
                        mask.draw(run)
                    }
                    layer.fill(Path(lineRect), with: .color(color))
                }
            }

            for line in layout {
                let lineRect = line.typographicBounds.rect
                for run in line {
                    let attrs = run[RenderHowAttribute.self]
                    let runRect = run.typographicBounds.rect
                    if attrs?.underlined == true {
                        let yPosition = lineRect.origin.y + line.typographicBounds.ascent + line.typographicBounds.descent + 2
                        let start = CGPoint(x: runRect.origin.x, y: yPosition)
                        let end   = CGPoint(x: runRect.origin.x + runRect.size.width, y: yPosition)
                        var path = Path()
                        path.move(to: start)
                        path.addLine(to: end)
                        context.stroke(
                            path,
                            with: .color(verseSelectionStyle.color),
                            style: verseSelectionStyle.strokeStyle
                        )
                    }
                    let textColor = attrs?.textColor
                    if attrs?.footnoteImage == true {
                        let iconRect = footnoteIconRect(for: runRect)
                        if attrs?.isDimmed == true && dimProgress > 0 {
                            if dimProgress < 1 {
                                var fullColorContext = context
                                fullColorContext.opacity = 1 - dimProgress
                                if let textColor {
                                    drawFootnoteIcon(in: &fullColorContext, iconRect: iconRect, color: textColor)
                                } else {
                                    fullColorContext.draw(footnoteImage, in: iconRect)
                                }
                            }
                            context.drawLayer { layer in
                                layer.opacity = dimProgress
                                drawFootnoteIcon(in: &layer, iconRect: iconRect, color: dimmedTextColor)
                            }
                        } else {
                            if let textColor {
                                drawFootnoteIcon(in: &context, iconRect: iconRect, color: textColor)
                            } else {
                                context.draw(footnoteImage, in: iconRect)
                            }
                        }
                    } else if attrs?.isDimmed == true && dimProgress > 0 {
                        // Paint the muted color through a mask over the original glyph.
                        if dimProgress < 1 {
                            var fullColorContext = context
                            fullColorContext.opacity = 1 - dimProgress
                            if let textColor {
                                drawRun(run, lineRect: lineRect, in: &fullColorContext, color: textColor)
                            } else {
                                fullColorContext.draw(run)
                            }
                        }
                        context.drawLayer { layer in
                            layer.opacity = dimProgress
                            drawRun(run, lineRect: lineRect, in: &layer, color: dimmedTextColor)
                        }
                    } else {
                        if let textColor {
                            drawRun(run, lineRect: lineRect, in: &context, color: textColor)
                        } else {
                            context.draw(run)
                        }
                    }
                }
            }
        }
    }

    struct RenderHowAttribute: TextAttribute {
        var underlined = false
        var footnoteImage = false
        var isDimmed = false
        var highlightColor: Color?
        var isIndent = false
        var isWhitespace = false
        var textColor: Color?
    }

    /// Reserves inline space with the number's attributes, so padding wraps and renders as part of the marker.
    static func paddedVerseIndicator(_ text: AttributedString, style: BibleVerseIndicatorStyle) -> AttributedString {
        guard style.hasInlinePadding else {
            return text
        }
        let space = AttributedString("\u{00a0}", attributes: text.runs.first?.attributes ?? AttributeContainer())
        return space + text + space
    }

    private func whitespaceSegments(of string: AttributedString) -> [(text: AttributedString, isWhitespace: Bool)] {
        let characters = string.characters
        guard let first = characters.firstIndex(where: { !$0.isWhitespace }),
              let last = characters.lastIndex(where: { !$0.isWhitespace }) else {
            return [(string, true)]
        }
        let end = characters.index(after: last)
        let segments: [(text: AttributedString, isWhitespace: Bool)] = [
            (AttributedString(string[string.startIndex..<first]), true),
            (AttributedString(string[first..<end]), false),
            (AttributedString(string[end..<string.endIndex]), true)
        ]
        return segments.filter { !$0.text.characters.isEmpty }
    }

    /// Gives headings the version's base direction when their first character belongs
    /// to another script, as in NIV Psalm 119's Hebrew acrostic letters.
    /// Opposite-script-only headings also use the version's paragraph direction.
    /// The mark is display-only so stored text and Reader copy/share data stay unchanged.
    static func textForDisplay(_ text: AttributedString, layoutDirection: LayoutDirection) -> AttributedString {
        guard let firstRun = text.runs.first, firstRun.bibleTextCategory == .header else {
            return text
        }
        var directionMark = AttributedString(layoutDirection == .rightToLeft ? "\u{200f}" : "\u{200e}")
        directionMark.setAttributes(firstRun.attributes)
        return directionMark + text
    }

    private func textView(for double: BibleAttributedString, firstLineHeadIndent: Int, blockId: UUID, textOptions: BibleTextOptions, darkMode: Bool) -> some View {
        let string = Self.textForDisplay(double.asAttributedString, layoutDirection: versionLayoutDirection)
        // Copy the category from AttributedString-world into Text-world.
        // textCombo is a Text object built up from multiple Text objects,
        // each with its own customAttribute value for how to render.
        let fonts = BibleTextFonts(familyName: textOptions.fontFamily, baseSize: textOptions.fontSize)
        var textCombo = Text(indentString(firstLineHeadIndent))
            .font(fonts.font(for: .font100em))
            .customAttribute(RenderHowAttribute(isIndent: true))
        let rendererPaintsHighlight: Bool
        if #available(iOS 18.0, *) {
            rendererPaintsHighlight = true
        } else {
            rendererPaintsHighlight = false
        }
        let resolvedTextColor = textOptions.textColor ?? .primary
        let runs = string.runs[\.bibleTextCategory, \.bibleReference]
        for (runIndex, run) in runs.enumerated() {
            let category = run.0 // as? BibleTextCategory
            let reference: BibleReference? = run.1 // as? BibleReference
            let range = run.2
            var t = AttributedString(string[range])
            var isUnderlined = false
            var highlightColor: Color?
            var textColorOverride: Color?
            var usesWhiteHighlightText = false
            if let reference {
                if let highlight = highlightFor(reference: reference) {
                    highlightColor = highlight.highlightFill(isDarkTheme: darkMode)
                    usesWhiteHighlightText = !darkMode && highlight.isDarkHighlight
                    if usesWhiteHighlightText {
                        if category == .scripture || category == .verseLabel || category == .footnoteImage {
                            textColorOverride = .white
                        }
                    } else if category == .verseLabel {
                        textColorOverride = resolvedTextColor
                    }
                    if let textColorOverride, category != .footnoteImage {
                        t.foregroundColor = textColorOverride
                    }
                    if !rendererPaintsHighlight && (category == .scripture || category == .verseLabel) {
                        t.backgroundColor = highlightColor
                    }
                }
                isUnderlined = isSelected(reference) && category == .scripture
            }
            let isDimmed = isReferenceDimmed(reference, category: category)
            if isDimmed {
                // Drop the link so its `.tint` color doesn't
                // repaint over the dimmed color the renderer draws.
                t.link = nil
            }
            let isHighlightCategory = category == .scripture || category == .verseLabel || category == .footnoteImage
            let indicatorStyle = category == .verseLabel ? reference.flatMap { verseIndicatorStyle?($0) } : nil
            let decorationStyle = rendererPaintsHighlight && isHighlightCategory ? reference.flatMap { verseDecorationStyle?($0) } : nil
            let segments = (isHighlightCategory && highlightColor != nil) || indicatorStyle != nil || decorationStyle != nil
                ? whitespaceSegments(of: t)
                : [(text: t, isWhitespace: false)]
            for segment in segments {
                var segmentText = segment.text
                let indicator = !segment.isWhitespace ? indicatorStyle : nil
                if let indicator, let reference {
                    segmentText = Self.paddedVerseIndicator(segmentText, style: indicator)
                    segmentText.foregroundColor = usesWhiteHighlightText ? .white :
                        indicator.foregroundColor ?? textOptions.verseNumberColor ?? textColorOverride ?? resolvedTextColor
                    if !rendererPaintsHighlight {
                        segmentText.backgroundColor = indicator.backgroundColor
                    }
                    if onVerseIndicatorSelected != nil {
                        if #available(iOS 18.0, *) {
                            segmentText.link = nil
                        } else {
                            segmentText.link = URL(string: "\(Self.indicatorLinkScheme)://\(reference.versionId)/\(reference.passageId)")
                        }
                    }
                }
                var renderedSegment = Text(segmentText).customAttribute(
                    RenderHowAttribute(
                        underlined: isUnderlined,
                        footnoteImage: category == .footnoteImage,
                        isDimmed: isDimmed,
                        highlightColor: isHighlightCategory ? highlightColor : nil,
                        isWhitespace: segment.isWhitespace,
                        textColor: indicator == nil ? textColorOverride : nil
                    )
                )
                if let indicator, let reference {
                    renderedSegment = renderedSegment.customAttribute(IndicatorAttribute(
                        id: IndicatorID(blockID: blockId, runIndex: runIndex), reference: reference, style: indicator, isDimmed: isDimmed
                    ))
                    if #unavailable(iOS 18.0), let label = indicator.accessibilityLabel {
                        renderedSegment = renderedSegment.accessibilityLabel(Text(label))
                    }
                }
                if let decorationStyle, let reference {
                    renderedSegment = renderedSegment.customAttribute(DecorationAttribute(
                        decoration: VerseDecoration(reference: reference, style: decorationStyle, isDimmed: isDimmed),
                        isWhitespace: segment.isWhitespace
                    ))
                }
                // swiftlint:disable:next shorthand_operator
                textCombo = textCombo + renderedSegment
            }
        }
        
        let retValue = textCombo
            // Verse runs carry link attributes (for OpenURLAction tap routing), so the
            // effective text color comes from .tint, not .foregroundStyle.
            .tint(resolvedTextColor)
            .fixedSize(horizontal: false, vertical: true)
            .lineSpacing(fontRelativeLineSpacing(textOptions: textOptions))
            // Highlight state goes into `.accessibilityIdentifier`, NOT
            // `.accessibilityValue`. Rationale: VoiceOver reads value but
            // never identifier — real assistive-tech users hear scripture
            // only (matches the Bible iOS app's model where highlights are
            // visual affordances, not narrated inline). UI automation
            // queries the identifier via Appium's `@name` fallback on
            // XCUIElementTypeStaticText.
            .accessibilityIdentifier(highlightSummary(for: string))
        if #available(iOS 18.0, *) {
            let dimmedTextColor = resolvedTextColor.opacity(Self.dimmedTextOpacity)
            return retValue.textRenderer(
                BibleRenderer(
                    verseSelectionStyle: textOptions.verseSelectionStyle,
                    dimmedTextColor: dimmedTextColor,
                    dimProgress: focusedReference == nil ? 0 : 1
                )
            )
            .animation(Self.focusAnimation, value: focusedReference)
        } else {
            return retValue
        }
    }

    /// Cross-platform color-name lookup. See BibleReaderDrawer for the
    /// same guard rationale — UIColor is UIKit-only, so macOS builds
    /// use NSColor. The output funnels into `.accessibilityIdentifier`
    /// (never spoken by VoiceOver), so the localized string Apple
    /// returns here is acceptable — it's data for automation, not
    /// narration.
    private func accessibilityColorName(for color: Color) -> String {
        #if canImport(UIKit)
        return UIColor(color).accessibilityName
        #elseif canImport(AppKit)
        return NSColor(color).accessibilityName
        #else
        return ""
        #endif
    }

    private func highlightSummary(for string: AttributedString) -> String {
        var parts: [String] = []
        var seen = Set<Int>()
        for run in string.runs[\.bibleTextCategory, \.bibleReference] {
            guard run.0 == .scripture, let ref = run.1, let verse = ref.verseStart else { continue }
            if seen.contains(verse) { continue }
            guard let color = highlightFor(reference: ref) else { continue }
            seen.insert(verse)
            parts.append("verse \(verse) highlighted \(accessibilityColorName(for: color))")
        }
        return parts.joined(separator: ", ")
    }
    
    /// Whether a run should be dimmed because a different reference is focused.
    /// Scripture, verse-label, heading, and image-footnote runs dim; runs belonging
    /// to the focused reference keep full color.
    private func isReferenceDimmed(_ reference: BibleReference?, category: BibleTextCategory?) -> Bool {
        guard let focusedReference,
              category == .scripture || category == .verseLabel || category == .header ||
              category == .footnoteImage else {
            return false
        }
        guard let reference else {
            return true
        }
        return !focusedReference.contains(with: reference)
    }
    
    func fontRelativeLineSpacing(textOptions: BibleTextOptions) -> CGFloat {
        textOptions.fontSize * (textOptions.lineSpacing ?? 0.4)
    }

    /// ignoreMarginTop is used so that the topmost block won't have a top margin applied.
    /// previousMarginBottom is provided so that it and the current marginTop can be merged together, mirroring how CSS works.
    private func emitTextBlock(
        _ block: BibleTextBlock, textOptions: BibleTextOptions, ignoreMarginTop: Bool, ignoreMarginBottom: Bool,
        previousMarginBottom: CGFloat, darkMode: Bool
    ) -> some View {
        textView(
            for: block.text,
            firstLineHeadIndent: block.firstLineHeadIndent,
            blockId: block.id,
            textOptions: textOptions,
            darkMode: darkMode
        )
        .multilineTextAlignment(block.alignment)
        .padding(.leading, CGFloat(8 * block.headIndent))
        .padding(.top, ignoreMarginTop ? 0 : max(0, block.marginTop - previousMarginBottom))
        .padding(.bottom, ignoreMarginBottom ? 0 : block.marginBottom + fontRelativeLineSpacing(textOptions: textOptions) + (textOptions.paragraphSpacing ?? 0))
    }

    private func emitTableRows(_ doubleRows: [[BibleAttributedString]], textOptions: BibleTextOptions, darkMode: Bool) -> some View {
        // First, make sure each row has the same number of cells
        let numCols = doubleRows.map({ $0.count }).max() ?? 0
        let theRows = doubleRows.map { cells in
            var modCells = cells  // copy so we can change it
            while modCells.count < numCols {
                modCells.append(BibleAttributedString())
            }
            return TableRowDoubleStrings(doubles: modCells.map { str in TableCellDoubleString(double: str) })
        }

        return Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 15, verticalSpacing: 10) {
            ForEach(theRows, id: \.self) { row in
                GridRow {
                    ForEach(Array(row.doubles.enumerated()), id: \.element) { index, cell in
                        let isTrailingCell = index == row.doubles.count - 1 && index > 0
                        // below works around a Grid weirdness where it would add extra space
                        let string = cell.double.characters.isEmpty ? BibleAttributedString(" ") : cell.double
                        textView(
                            for: string,
                            firstLineHeadIndent: 0,
                            blockId: cell.id,
                            textOptions: textOptions,
                            darkMode: darkMode
                        )
                        .fixedSize(horizontal: isTrailingCell, vertical: true)
                        .frame(
                            maxWidth: index == 0 ? .infinity : nil,
                            alignment: isTrailingCell ? .trailing : .leading
                        )
                        .gridColumnAlignment(isTrailingCell ? .trailing : .leading)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
    }

    private func isSelected(_ reference: BibleReference) -> Bool {
        for verse in selectedVerses {
            if verse.chapter == reference.chapter && verse.verseStart == reference.verseStart {
                return true
            }
        }
        return false
    }

    private func highlightFor(reference: BibleReference) -> Color? {
        // Rendered runs carry a single-verse reference. A STORED highlight
        // may cover a range (e.g. v1–v5), so match by inclusion in
        // [verseStart, verseEnd] — not verseStart equality, which would
        // announce only the first verse of every range and drop the rest.
        guard let refVerse = reference.verseStart else {
            return nil
        }
        for highlight in ourHighlights {
            guard highlight.reference.chapter == reference.chapter,
                  let start = highlight.reference.verseStart else { continue }
            let end = highlight.reference.verseEnd ?? start
            if refVerse >= start && refVerse <= end {
                return Color(hex: highlight.color)
            }
        }
        return nil
    }

    // so that the Grid has a Hashable, Identifiable list to work with
    private struct TableCellDoubleString: Hashable, Identifiable {
        let id = UUID()  // for Identifiable
        let double: BibleAttributedString
    }

    private struct TableRowDoubleStrings: Hashable, Identifiable {
        let id = UUID()  // for Identifiable
        let doubles: [TableCellDoubleString]
    }

}
