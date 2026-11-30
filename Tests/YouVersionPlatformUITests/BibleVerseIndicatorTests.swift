import SwiftUI
import Testing
import YouVersionPlatformCore
@testable import YouVersionPlatformUI

@MainActor
struct BibleVerseIndicatorTests {
    @Test
    func splitMarkerRunsShareOneBackgroundWithoutRepeatedAlphaFills() throws {
        let reference = BibleReference(versionId: 3034, bookId: "GEN", chapter: 1, verse: 3)
        let style = BibleVerseIndicatorStyle(backgroundColor: .gray.opacity(0.25), minimumHitTargetSize: CGSize(width: 30, height: 30))
        let indicator = BibleTextView.IndicatorAttribute(
            id: BibleTextView.IndicatorID(blockID: UUID(), runIndex: 0), reference: reference, style: style, isDimmed: false
        )
        let backgrounds = BibleTextView.mergedIndicatorBackgrounds([
            BibleTextView.IndicatorBackground(indicator: indicator, bounds: CGRect(x: 10, y: 5, width: 4, height: 12)),
            BibleTextView.IndicatorBackground(indicator: indicator, bounds: CGRect(x: 14, y: 5, width: 8, height: 12)),
            BibleTextView.IndicatorBackground(indicator: indicator, bounds: CGRect(x: 22, y: 5, width: 4, height: 12))
        ])
        #expect(backgrounds.count == 1)
        #expect(try #require(backgrounds.first).bounds == CGRect(x: 10, y: 5, width: 16, height: 12))
    }

    @Test
    func inlinePaddingUsesNonbreakingSpacesAndPreservesNumberAttributes() {
        var number = AttributedString("12")
        number.font = .caption
        number.baselineOffset = 4
        let style = BibleVerseIndicatorStyle(
            backgroundColor: .blue, minimumHitTargetSize: CGSize(width: 30, height: 30), hasInlinePadding: true
        )
        let padded = BibleTextView.paddedVerseIndicator(number, style: style)
        #expect(String(padded.characters) == "\u{00a0}12\u{00a0}")
        #expect(padded.runs.allSatisfy { $0.font == .caption && $0.baselineOffset == 4 })
        let plain = BibleVerseIndicatorStyle(backgroundColor: .blue, minimumHitTargetSize: CGSize(width: 30, height: 30))
        #expect(BibleTextView.paddedVerseIndicator(number, style: plain) == number)
    }

    @Test
    func modifierConfiguresIndicatorsForEveryInitializer() {
        let chapter = BibleReference(versionId: 3034, bookId: "GEN", chapter: 1)
        let reference = BibleReference(versionId: 3034, bookId: "GEN", chapter: 1, verse: 3)
        let style = BibleVerseIndicatorStyle(backgroundColor: .blue, minimumHitTargetSize: CGSize(width: 30, height: 30))
        var selected: [BibleReference] = []
        let provider: (BibleReference) -> BibleVerseIndicatorStyle? = { $0 == reference ? style : nil }
        let action: (BibleReference) -> Void = { selected.append($0) }
        let html = "<div class='yv-v' v='GEN.1.3'><span class='yv-vlbl'>3</span>Text.</div>"
        let views = [
            BibleTextView(chapter),
            BibleTextView(chapter, selectedVerses: .constant([])),
            BibleTextView(html: html, reference: chapter)
        ]
        for original in views {
            let view = original.withVerseIndicators(style: provider, onSelected: action)
            #expect(original.verseIndicatorStyle == nil)
            #expect(view.verseIndicatorStyle?(reference) == style)
            #expect(view.verseIndicatorStyle?(BibleReference(versionId: 3034, bookId: "GEN", chapter: 1, verse: 2)) == nil)
            view.onVerseIndicatorSelected?(reference)
        }
        #expect(selected == [reference, reference, reference])
    }

    @Test(arguments: [true, false])
    func suppliedHTMLHasIndicatorLabelsWhenVerseNumbersAreEnabled(renderVerseNumbers: Bool) throws {
        let html = """
        <div class="p">
            <span class="yv-v" v="3"></span><span class="yv-vlbl">3</span>Verse text.
        </div>
        """
        let reference = BibleReference(versionId: 3034, bookId: "GEN", chapter: 1, verse: 3)
        let original = BibleTextView(
            html: html, reference: reference, textOptions: BibleTextOptions(renderVerseNumbers: renderVerseNumbers)
        )
        let style = BibleVerseIndicatorStyle(backgroundColor: .blue, minimumHitTargetSize: CGSize(width: 30, height: 30))
        let configured = original
            .withVerseIndicators(style: { _ in nil }, onSelected: { _ in })
            .withVerseIndicators(style: { _ in style }, onSelected: { _ in })

        let blocks = try #require(configured.suppliedBlocks)
        let labels = blocks.flatMap { block in
            block.text.asAttributedString.runs.compactMap { run in
                run.bibleTextCategory == .verseLabel ? run.bibleReference : nil
            }
        }
        #expect(labels == (renderVerseNumbers ? [reference] : []))
        #expect(blocks.contains { $0.text.characters.contains("Verse text.") })

        let originalBlocks = try #require(original.suppliedBlocks)
        #expect(originalBlocks.allSatisfy { block in
            block.text.asAttributedString.runs.allSatisfy { $0.bibleTextCategory != .verseLabel }
        })
    }
}
