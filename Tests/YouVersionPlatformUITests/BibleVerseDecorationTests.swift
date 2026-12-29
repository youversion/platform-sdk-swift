import SwiftUI
import Testing
import YouVersionPlatformCore
@testable import YouVersionPlatformUI

@MainActor
struct BibleVerseDecorationTests {
    private typealias Decoration = BibleTextView.VerseDecoration

    // fontSize 12 gives lineWidth 1, margin 6, and an underline 1.2 below the baseline.
    // lineSpacing 8 gives bands that reach 4 past a block and meet 4 below each line.
    private let metrics = BibleTextView.DecorationMetrics(fontSize: 12, lineSpacing: 8, padding: 2, cornerRadius: 3)

    private func decoration(_ verse: Int, _ style: BibleVerseDecorationStyle) -> Decoration {
        Decoration(reference: BibleReference(versionId: 3034, bookId: "GEN", chapter: 1, verse: verse), style: style, isDimmed: false)
    }

    private func run(_ decoration: Decoration, _ minX: CGFloat, _ maxX: CGFloat, isWhitespace: Bool = false) -> HighlightRun<Decoration> {
        HighlightRun(style: decoration, minX: minX, maxX: maxX, isWhitespace: isWhitespace)
    }

    /// A 20-point line whose baseline is 15 below its top.
    private func line(
        _ y: CGFloat, _ runs: [HighlightRun<Decoration>], minX: CGFloat = 0, width: CGFloat = 200
    ) -> BibleTextView.DecoratedLine {
        BibleTextView.DecoratedLine(line: HighlightLine(bounds: CGRect(x: minX, y: y, width: width, height: 20), runs: runs), baseline: y + 15)
    }

    /// The points of each subpath, so a test can check every stroke the canvas will draw.
    private func polylines(of path: Path) -> [[CGPoint]] {
        var result: [[CGPoint]] = []
        path.forEach { element in
            switch element {
            case .move(let point):
                result.append([point])
            case .line(let point):
                result[result.count - 1].append(point)
            default:
                break
            }
        }
        return result
    }

    /// Path keeps its points in single precision, so fractional sizes such as the bracket width round.
    private func isClose(_ lhs: [[CGPoint]], _ rhs: [[CGPoint]]) -> Bool {
        let left: [CGPoint] = Array(lhs.joined())
        let right: [CGPoint] = Array(rhs.joined())
        let isSameShape = lhs.map(\.count) == rhs.map(\.count)
        return isSameShape && zip(left, right).allSatisfy { (pair: (CGPoint, CGPoint)) -> Bool in
            abs(pair.0.x - pair.1.x) < 0.001 && abs(pair.0.y - pair.1.y) < 0.001
        }
    }

    /// Each preset has its own shape, and tinting one changes only its color.
    @Test
    func presetsAreDistinctAndTintingKeepsTheShape() {
        let presets: [BibleVerseDecorationStyle] = [.underline, .outline, .leadingBracket, .leadingLine]
        #expect(Set(presets.map(\.shape)).count == presets.count)
        for preset in presets {
            let tinted = preset.tinted(.orange)
            #expect(tinted.shape == preset.shape)
            #expect(tinted.color == .orange)
            #expect(tinted == preset.tinted(.orange))
            #expect(tinted != preset.tinted(.blue))
        }
    }

    /// The modifier returns a configured copy, leaving the original view and its indicators unchanged.
    @Test
    func modifierConfiguresDecorationsForEveryInitializer() {
        let chapter = BibleReference(versionId: 3034, bookId: "GEN", chapter: 1)
        let marked = BibleReference(versionId: 3034, bookId: "GEN", chapter: 1, verse: 3)
        let html = "<div class='yv-v' v='GEN.1.3'><span class='yv-vlbl'>3</span>Text.</div>"
        let views = [
            BibleTextView(chapter),
            BibleTextView(chapter, selectedVerses: .constant([])),
            BibleTextView(html: html, reference: chapter)
        ]
        for original in views {
            let view = original.withVerseDecorations { $0 == marked ? .outline : nil }
            #expect(original.verseDecorationStyle == nil)
            #expect(view.verseDecorationStyle?(marked) == .outline)
            #expect(view.verseDecorationStyle?(BibleReference(versionId: 3034, bookId: "GEN", chapter: 1, verse: 2)) == nil)
            #expect(view.verseIndicatorStyle == nil)
        }
    }

    /// Verse 3 starts after 80 points on the first line, fills the second, and ends at 120 on the third,
    /// followed by a trailing space that must not be underlined. Each underline sits 1.2 below its line's
    /// baseline of 15, 43 or 71.
    @Test
    func underlineFollowsEachLineOfAWrappedVerse() throws {
        let verse = decoration(3, .underline)
        let blocks = [[
            line(0, [run(verse, 80, 90), run(verse, 90, 200)]),
            line(28, [run(verse, 0, 200)]),
            line(56, [run(verse, 0, 120), run(verse, 120, 124, isWhitespace: true)])
        ]]
        let paths = BibleTextView.decorationPaths(for: blocks, metrics: metrics, layoutDirection: .leftToRight)
        #expect(paths.map(\.decoration) == [verse])
        #expect(isClose(polylines(of: try #require(paths.first).path), [
            [CGPoint(x: 80, y: 16.2), CGPoint(x: 200, y: 16.2)],
            [CGPoint(x: 0, y: 44.2), CGPoint(x: 200, y: 44.2)],
            [CGPoint(x: 0, y: 72.2), CGPoint(x: 120, y: 72.2)]
        ]))
    }

    /// The space between verses 3 and 4 is split at 102, and each underline stops one line width short of it.
    @Test
    func neighboringUnderlinesOnOneLineStayApart() {
        let verse3 = decoration(3, .underline.tinted(.orange))
        let verse4 = decoration(4, .underline.tinted(.blue))
        let blocks = [[
            line(0, [run(verse3, 0, 100), run(verse3, 100, 104, isWhitespace: true), run(verse4, 104, 180)])
        ]]
        let paths = BibleTextView.decorationPaths(for: blocks, metrics: metrics, layoutDirection: .leftToRight)
        #expect(paths.map(\.decoration) == [verse3, verse4])
        #expect(paths.count == 2)
        #expect(isClose(polylines(of: paths[0].path), [[CGPoint(x: 0, y: 16.2), CGPoint(x: 101, y: 16.2)]]))
        #expect(isClose(polylines(of: paths[1].path), [[CGPoint(x: 103, y: 16.2), CGPoint(x: 180, y: 16.2)]]))
    }

    /// Bands are -4...24 and 24...52. With padding 2 the runs 120...200 and 0...60 do not overlap,
    /// so the verse gets two outlines whose union reaches 2 past the runs and to the band edges.
    @Test
    func outlineUsesHighlightEdgesAcrossLines() throws {
        let verse = decoration(3, .outline)
        let blocks = [[
            line(0, [run(verse, 120, 200)]),
            line(28, [run(verse, 0, 60)])
        ]]
        let paths = BibleTextView.decorationPaths(for: blocks, metrics: metrics, layoutDirection: .leftToRight)
        let path = try #require(paths.first).path
        #expect(paths.count == 1)
        #expect(polylines(of: path).count == 2)
        let bounds = path.boundingRect
        let expected = CGRect(x: -2, y: -4, width: 204, height: 56)
        #expect(abs(bounds.minX - expected.minX) < 0.01 && abs(bounds.maxX - expected.maxX) < 0.01)
        #expect(abs(bounds.minY - expected.minY) < 0.01 && abs(bounds.maxY - expected.maxY) < 0.01)
    }

    /// An undecorated footnote marker at 80...100 splits the second line, so the verse is built from three
    /// outlines and two joins. Only its outer border is stroked: nothing crosses the text at the join, y = 24.
    @Test
    func outlineOfASplitLineHasNoInnerEdges() throws {
        let verse = decoration(3, .outline)
        let blocks = [[
            line(0, [run(verse, 0, 200)]),
            line(28, [run(verse, 0, 80), run(verse, 100, 200)])
        ]]
        let paths = BibleTextView.decorationPaths(for: blocks, metrics: metrics, layoutDirection: .leftToRight)
        let path = try #require(paths.first).path
        let stroke = path.strokedPath(StrokeStyle(lineWidth: metrics.lineWidth))
        #expect(polylines(of: path).count == 1)
        for x: CGFloat in [40, 150] {
            for y in stride(from: CGFloat(0), through: 48, by: 0.25) {
                #expect(!stroke.contains(CGPoint(x: x, y: y)))
            }
            #expect(stroke.contains(CGPoint(x: x, y: -4)))
            #expect(stroke.contains(CGPoint(x: x, y: 52)))
        }
        #expect(stroke.contains(CGPoint(x: 90, y: 24)))
    }

    /// The space between outlined verse 3 and underlined verse 4 is split at 101. The outline ends there without
    /// its padding, and the underline starts one line width later, so their strokes do not overlap.
    @Test
    func outlineMeetsANeighboringUnderlineWithoutOverlap() throws {
        let verse3 = decoration(3, .outline)
        let verse4 = decoration(4, .underline)
        let blocks = [[
            line(0, [run(verse3, 0, 100), run(verse3, 100, 102, isWhitespace: true), run(verse4, 102, 180)])
        ]]
        let paths = BibleTextView.decorationPaths(for: blocks, metrics: metrics, layoutDirection: .leftToRight)
        let outline = try #require(paths.first { $0.decoration == verse3 }).path.boundingRect
        let underline = try #require(paths.first { $0.decoration == verse4 }).path.boundingRect
        #expect(abs(outline.maxX - 101) < 0.01)
        #expect(abs(underline.minX - 102) < 0.01)
    }

    /// Two table cells sit side by side and the first one wraps, so the lines' tops run 0, 28, 0.
    /// The marks still reach the bottom of the wrapped line at 48.
    @Test(arguments: [BibleVerseDecorationStyle.leadingBracket, .leadingLine])
    func leadingMarksCoverAWrappedTableCell(style: BibleVerseDecorationStyle) throws {
        let verse = decoration(3, style)
        let blocks = [
            [line(0, [run(verse, 0, 90)], width: 90), line(28, [run(verse, 0, 60)], width: 60)],
            [line(0, [run(verse, 110, 200)], minX: 110, width: 90)]
        ]
        let paths = BibleTextView.decorationPaths(for: blocks, metrics: metrics, layoutDirection: .leftToRight)
        let bounds = try #require(paths.first).path.boundingRect
        #expect(abs(bounds.minY) < 0.01)
        #expect(abs(bounds.maxY - 48) < 0.01)
    }

    /// Verse 3 wraps over three lines that start at x = 0, so the line sits 6 (the margin) before them,
    /// from the first line's top to the last line's bottom.
    @Test
    func leadingLineSpansEveryLineOfTheVerse() throws {
        let verse = decoration(3, .leadingLine)
        let blocks = [[
            line(0, [run(verse, 120, 200)]),
            line(28, [run(verse, 0, 200)]),
            line(56, [run(verse, 0, 50)]),
            line(84, [])
        ]]
        let paths = BibleTextView.decorationPaths(for: blocks, metrics: metrics, layoutDirection: .leftToRight)
        #expect(polylines(of: try #require(paths.first).path) == [[CGPoint(x: -6, y: 0), CGPoint(x: -6, y: 76)]])
    }

    /// Right-aligned lines end at x = 200. In right-to-left text the bracket sits 6 after that edge with its
    /// ends pointing left, toward the text. The same lines read left to right put it 6 before x = 20.
    @Test(arguments: [LayoutDirection.rightToLeft, .leftToRight])
    func leadingBracketSitsOnTheVersionsLeadingSide(layoutDirection: LayoutDirection) throws {
        let verse = decoration(3, .leadingBracket)
        let blocks = [[
            line(0, [run(verse, 20, 100)], minX: 20, width: 180),
            line(28, [run(verse, 60, 200)], minX: 60, width: 140)
        ]]
        let paths = BibleTextView.decorationPaths(for: blocks, metrics: metrics, layoutDirection: layoutDirection)
        let isRightToLeft = layoutDirection == .rightToLeft
        let x: CGFloat = isRightToLeft ? 206 : 14
        let tickEndX = isRightToLeft ? x - metrics.bracketWidth : x + metrics.bracketWidth
        #expect(isClose(polylines(of: try #require(paths.first).path), [[
            CGPoint(x: tickEndX, y: 0),
            CGPoint(x: x, y: 0),
            CGPoint(x: x, y: 48),
            CGPoint(x: tickEndX, y: 48)
        ]]))
    }

    /// Lines with no decorated verses produce no paths.
    @Test
    func linesWithoutDecoratedRunsDrawNothing() {
        let blocks = [[line(0, []), line(28, [])]]
        #expect(BibleTextView.decorationPaths(for: blocks, metrics: metrics, layoutDirection: .leftToRight).isEmpty)
    }

    /// Verse 3 is underlined and ends on the first line; verse 4 is outlined from the second line, so its outline's
    /// top edge runs along the band boundary at 24. The underline at 16.2 must stay clear of that stroke and of the
    /// line's bottom at 20, below which the selected-verse underline is drawn.
    @Test
    func underlineStaysClearOfAnOutlineOnTheNextLine() throws {
        let verse3 = decoration(3, .underline)
        let verse4 = decoration(4, .outline)
        let blocks = [[
            line(0, [run(verse3, 0, 200)]),
            line(28, [run(verse4, 0, 200)])
        ]]
        let paths = BibleTextView.decorationPaths(for: blocks, metrics: metrics, layoutDirection: .leftToRight)
        let underline = try #require(paths.first { $0.decoration == verse3 }).path.boundingRect
        let outline = try #require(paths.first { $0.decoration == verse4 }).path.boundingRect
        #expect(underline.maxY + metrics.lineWidth / 2 < 20)
        #expect(underline.maxY + metrics.lineWidth / 2 < outline.minY - metrics.lineWidth / 2)
    }

    #if canImport(UIKit)
    /// Decorating verses leaves the laid-out text the same size, so nothing around it moves.
    @Test
    func decorationsDoNotChangeTheTextSize() {
        let html = """
        <div class="p"><span class="yv-v" v="1"></span><span class="yv-vlbl">1</span>In the beginning God created the heavens and the earth. \
        <span class="yv-v" v="2"></span><span class="yv-vlbl">2</span>Now the earth was formless and void, and darkness was over the surface of the deep.</div>
        """
        let reference = BibleReference(versionId: 3034, bookId: "GEN", chapter: 1)
        let plain = BibleTextView(html: html, reference: reference, textOptions: BibleTextOptions(renderVerseNumbers: true))
        let decorated = plain.withVerseDecorations { $0.verseStart == 1 ? .leadingBracket : .underline }
        let proposal = CGSize(width: 240, height: CGFloat.infinity)
        let plainSize = UIHostingController(rootView: plain).sizeThatFits(in: proposal)
        let decoratedSize = UIHostingController(rootView: decorated).sizeThatFits(in: proposal)
        #expect(plainSize.height > 0)
        #expect(decoratedSize == plainSize)
    }
    #endif
}
