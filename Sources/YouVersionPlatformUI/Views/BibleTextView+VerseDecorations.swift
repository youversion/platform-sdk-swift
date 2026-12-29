import SwiftUI
import YouVersionPlatformCore

extension BibleTextView {
    struct VerseDecoration: Equatable {
        let reference: BibleReference
        let style: BibleVerseDecorationStyle
        let isDimmed: Bool
    }

    struct DecorationAttribute: TextAttribute {
        let decoration: VerseDecoration
        let isWhitespace: Bool

        /// Hashes the verse, its decoration's appearance, and whether the run is whitespace.
        func hash(into hasher: inout Hasher) {
            hasher.combine(decoration.reference)
            hasher.combine(decoration.style.color)
            hasher.combine(decoration.style.shape)
            hasher.combine(decoration.isDimmed)
            hasher.combine(isWhitespace)
        }
    }

    /// One laid-out line with its decorated runs and its baseline, in the highlight layer's coordinates.
    struct DecoratedLine {
        let line: HighlightLine<VerseDecoration>
        let baseline: CGFloat
    }

    /// Sizes that scale decorations with the text.
    struct DecorationMetrics {
        let lineWidth: CGFloat
        let lineSpacing: CGFloat
        let padding: CGFloat
        let cornerRadius: CGFloat
        let margin: CGFloat
        let bracketWidth: CGFloat
        /// How far below the baseline an underline is drawn. Staying above the descent keeps it clear of
        /// the selected-verse underline and of the band edges that outlines and highlights share.
        let underlineOffset: CGFloat

        /// Creates metrics for text of `fontSize`. Outlines use the highlight's `padding` and `cornerRadius`.
        init(fontSize: CGFloat, lineSpacing: CGFloat, padding: CGFloat, cornerRadius: CGFloat) {
            lineWidth = max(1, fontSize / 12)
            self.lineSpacing = lineSpacing
            self.padding = padding
            self.cornerRadius = cornerRadius
            margin = fontSize / 2
            bracketWidth = fontSize * 0.3
            underlineOffset = max(lineWidth, fontSize / 10)
        }

        /// How far a decoration can reach outside the text's frame.
        var overflow: CGFloat {
            max(padding, margin) + lineWidth
        }
    }

    /// Returns one laid-out line's decorated runs and baseline, offset by the text's `origin`.
    @available(iOS 18.0, *)
    static func decoratedLine(_ line: Text.Layout.Line, origin: CGPoint) -> DecoratedLine {
        let bounds = line.typographicBounds.rect.offsetBy(dx: origin.x, dy: origin.y)
        let runs = line.compactMap { run -> HighlightRun<VerseDecoration>? in
            guard let attribute = run[DecorationAttribute.self] else {
                return nil
            }
            let runBounds = run.typographicBounds.rect
            return HighlightRun(
                style: attribute.decoration,
                minX: runBounds.minX + origin.x,
                maxX: runBounds.maxX + origin.x,
                isWhitespace: attribute.isWhitespace
            )
        }
        return DecoratedLine(line: HighlightLine(bounds: bounds, runs: runs), baseline: bounds.minY + line.typographicBounds.ascent)
    }

    /// Returns the path to stroke for each decorated verse, top to bottom.
    ///
    /// Whitespace at the edges of a line is not decorated. Neighboring verses on one line share
    /// their meeting edge, and underlines stop short of it so each verse's line stays distinct.
    /// An outline made of several joined parts is merged into its outer border.
    /// - Parameters:
    ///   - decoratedBlocks: The lines of each text block, top to bottom, with their decorated runs.
    ///   - metrics: The sizes to draw with.
    ///   - layoutDirection: The text's direction, which decides the side the leading styles draw on.
    static func decorationPaths(
        for decoratedBlocks: [[DecoratedLine]],
        metrics: DecorationMetrics,
        layoutDirection: LayoutDirection
    ) -> [(decoration: VerseDecoration, path: Path)] {
        let blocks = decoratedBlocks.map { $0.map(\.line) }
        let baselines = decoratedBlocks.joined().map(\.baseline)
        let bands = HighlightOutline.bands(for: blocks, outerPadding: metrics.lineSpacing / 2)
        let lineBounds = blocks.joined().map(\.bounds)
        let outlines = HighlightOutline.paths(
            for: blocks,
            outerPadding: metrics.lineSpacing / 2,
            padding: metrics.padding,
            cornerRadius: metrics.cornerRadius,
            lineBands: bands
        )
        let groups = HighlightOutline.spansByStyle(lines: blocks.joined().map(\.runs), bands: Array(bands.joined()))
        return groups.map { group in
            let path: Path
            switch group.style.style.shape {
            case .underline:
                path = underlinePath(group.lines, baselines: baselines, metrics: metrics)
            case .outline:
                path = outlines.first { $0.style == group.style }?.path.normalized(eoFill: false) ?? Path()
            case .leadingBracket, .leadingLine:
                path = leadingPath(
                    group.lines, lineBounds: lineBounds, shape: group.style.style.shape,
                    metrics: metrics, layoutDirection: layoutDirection
                )
            }
            return (group.style, path)
        }
    }

    private static func underlinePath(_ spansByLine: [[HighlightSpan]], baselines: [CGFloat], metrics: DecorationMetrics) -> Path {
        var path = Path()
        for (spans, baseline) in zip(spansByLine, baselines) {
            let y = baseline + metrics.underlineOffset
            for span in spans {
                let minX = span.isLeadingEdgeShared ? span.minX + metrics.lineWidth : span.minX
                let maxX = span.isTrailingEdgeShared ? span.maxX - metrics.lineWidth : span.maxX
                guard maxX > minX else {
                    continue
                }
                path.move(to: CGPoint(x: minX, y: y))
                path.addLine(to: CGPoint(x: maxX, y: y))
            }
        }
        return path
    }

    private static func leadingPath(
        _ spansByLine: [[HighlightSpan]],
        lineBounds: [CGRect],
        shape: BibleVerseDecorationStyle.Shape,
        metrics: DecorationMetrics,
        layoutDirection: LayoutDirection
    ) -> Path {
        let decoratedLines = zip(spansByLine, lineBounds).filter { !$0.0.isEmpty }.map(\.1)
        guard let first = decoratedLines.first else {
            return Path()
        }
        let minY = decoratedLines.reduce(first.minY) { min($0, $1.minY) }
        let maxY = decoratedLines.reduce(first.maxY) { max($0, $1.maxY) }
        let isRightToLeft = layoutDirection == .rightToLeft
        let x = isRightToLeft
            ? decoratedLines.reduce(first.maxX) { max($0, $1.maxX) } + metrics.margin
            : decoratedLines.reduce(first.minX) { min($0, $1.minX) } - metrics.margin
        let tickEndX = x + (isRightToLeft ? -metrics.bracketWidth : metrics.bracketWidth)
        var path = Path()
        if shape == .leadingBracket {
            path.addLines([
                CGPoint(x: tickEndX, y: minY),
                CGPoint(x: x, y: minY),
                CGPoint(x: x, y: maxY),
                CGPoint(x: tickEndX, y: maxY)
            ])
        } else {
            path.addLines([CGPoint(x: x, y: minY), CGPoint(x: x, y: maxY)])
        }
        return path
    }
}
