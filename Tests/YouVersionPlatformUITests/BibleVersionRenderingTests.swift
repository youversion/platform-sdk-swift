import SwiftUI
import Testing
@testable import YouVersionPlatformCore
@testable import YouVersionPlatformUI

@MainActor
@Suite struct BibleVersionRenderingTests {
    private let defaultVersionId = 1
    private let fonts = BibleTextFonts(familyName: "Times New Roman", baseSize: 16)

    private func renderBlocks(
        html: String,
        reference: BibleReference,
        renderHeadlines: Bool = true,
        renderVerseNumbers: Bool = true,
        footnotesMode: BibleTextFootnoteMode = .none,
        footnoteMarker: BibleAttributedString? = nil
    ) async throws -> [BibleTextBlock] {
        let node = try BibleTextNode(html: html)

        let blocks = try await BibleVersionRendering.textBlocks(
            from: node,
            reference: reference,
            renderHeadlines: renderHeadlines,
            renderVerseNumbers: renderVerseNumbers,
            footnotesMode: footnotesMode,
            footnoteMarker: footnoteMarker,
            textColor: .black,
            wocColor: .red,
            fonts: fonts
        )

        return try #require(blocks)
    }

    /// Renders one body-font line per empty marker without attaching verse metadata.
    @Test(arguments: ["b", "ib"])
    func emptyBlankLineMarkersProduceUnlinkedBlankLines(blockClass: String) async throws {
        let blocks = try await renderBlocks(
            html: "<div><div class=\"\(blockClass)\"></div><div class=\"\(blockClass)\"> \n </div></div>",
            reference: BibleReference(versionId: 1, bookId: "GEN", chapter: 1)
        )
        #expect(blocks.count == 2)
        for block in blocks {
            #expect(block.text.characters == "\u{00a0}")
            #expect(block.text.asAttributedString.runs.allSatisfy { $0.link == nil })
            #expect(block.text.asAttributedString.runs.allSatisfy { $0.bibleReference == nil })
            #expect(block.text.asAttributedString.runs.allSatisfy { $0.bibleTextCategory == nil })
            #expect(block.text.asAttributedString.runs.first?.font == fonts.font(for: .font100em))
        }
    }

    /// Preserves prose in blank-line markers and filters spacers outside the verse range.
    @Test(arguments: ["b", "ib"])
    func blankLineMarkerPreservesTextAndRespectsVerseRange(blockClass: String) async throws {
        let html = """
        <div><div class="\(blockClass)"></div>
        <div class="\(blockClass)"><span class="yv-v" v="1"></span>First verse.</div>
        <div class="\(blockClass)"></div>
        <div class="p"><span class="yv-v" v="2"></span>Second verse.</div>
        <div class="\(blockClass)"></div>
        <div class="p"><span class="yv-v" v="3"></span>Third verse.</div>
        <div class="\(blockClass)"></div></div>
        """
        let chapterBlocks = try await renderBlocks(html: html, reference: BibleReference(versionId: 1, bookId: "GEN", chapter: 1))
        #expect(chapterBlocks.contains { $0.text.characters == "First verse." })
        let selectedBlocks = try await renderBlocks(html: html, reference: BibleReference(versionId: 1, bookId: "GEN", chapter: 1, verseStart: 2, verseEnd: 2))
        #expect(selectedBlocks.map(\.text.characters) == ["Second verse.", "\u{00a0}"])
    }

    /// Preserves the six Matthew introduction labels while skipping empty markers.
    @Test func introductionEndMarkersPreserveLabelsAndSkipEmptyBlocks() async throws {
        let html = """
        <div>
        <div class="ie"></div>
        <div class="ie">Mokomi:</div>
        <div class="iex">Bwɛndi Bopele bokoma Matayo</div>
        <div class="ie">Esika ekoma ibo:</div>
        <div class="iex">Endelo esika ekoma bo Bwɛndi Bopele</div>
        <div class="ie">Yanga ekoma ibo:</div>
        <div class="iex">Bwɛndi bomina Bopele bokomama</div>
        <div class="ie">Ilɔndi di buku:</div>
        <div class="iex">Mokomi o Bwɛndi ibubu Bopele</div>
        <div class="ie">Bikenge binɛnɛ bi buku:</div>
        <div class="iex">Bwɛndi Bopele bokoma Matayo bodii bokabanake</div>
        <div class="ie">Mondumba mobɔngedjama buku:</div>
        <div class="ili">1, 1-4, 11: Mbangi.</div>
        <div class="ie"> \n </div>
        </div>
        """
        let reference = BibleReference(versionId: 4524, bookId: "MAT", chapter: 1)
        let blocks = try await renderBlocks(html: html, reference: reference, renderHeadlines: false)
        #expect(blocks.map(\.text.characters) == [
            "Mokomi:", "Bwɛndi Bopele bokoma Matayo",
            "Esika ekoma ibo:", "Endelo esika ekoma bo Bwɛndi Bopele",
            "Yanga ekoma ibo:", "Bwɛndi bomina Bopele bokomama",
            "Ilɔndi di buku:", "Mokomi o Bwɛndi ibubu Bopele",
            "Bikenge binɛnɛ bi buku:", "Bwɛndi Bopele bokoma Matayo bodii bokabanake",
            "Mondumba mobɔngedjama buku:", "1, 1-4, 11: Mbangi.",
        ])
        for block in blocks.prefix(12).enumerated() where block.offset.isMultiple(of: 2) {
            #expect(block.element.marginTop == 0)
            #expect(block.element.marginBottom == 0)
            #expect(block.element.text.asAttributedString.runs.first?.font == fonts.font(for: .font100em))
        }
    }

    /// Uses the configured footnote mode for endnotes belonging to the selected verse.
    @Test func endnotesFollowFootnoteMode() async throws {
        let html = """
        <div><div class="p">
        <span class="yv-v" v="1"></span>N̂-lete tae, loe siri<span class="yv-n fe"><span class="fr">5.1 </span><span class="ft">Daw n̂-lete ta ne</span></span>.
        <span class="yv-v" v="2"></span>Next verse<span class="yv-n fe"><span class="ft">Outside range</span></span>.
        </div></div>
        """
        let reference = BibleReference(versionId: 1485, bookId: "REV", chapter: 5, verse: 1)
        for mode in [BibleTextFootnoteMode.none, .inline, .letters, .image, .marker] {
            try await assertEndnote(html: html, reference: reference, mode: mode)
        }
    }

    private func assertEndnote(html: String, reference: BibleReference, mode: BibleTextFootnoteMode) async throws {
        let marker = mode == .marker ? BibleAttributedString("※") : nil
        let blocks = try await renderBlocks(html: html, reference: reference, footnotesMode: mode, footnoteMarker: marker)
        let block = try #require(blocks.first)
        let runs = block.text.asAttributedString.runs
        #expect(!block.text.characters.contains("Outside range"))
        switch mode {
        case .none:
            #expect(block.text.characters == "N̂-lete tae, loe siri. ")
            #expect(block.footnotes.isEmpty)
        case .inline:
            #expect(block.text.characters.contains("5.1 Daw n̂-lete ta ne"))
            #expect(runs.contains { $0.bibleTextCategory == .footnoteText })
            #expect(block.footnotes.isEmpty)
        case .letters, .image, .marker:
            #expect(!block.text.characters.contains("Daw n̂-lete"))
            let note = try #require(block.footnotes.first)
            #expect(block.footnotes.count == 1)
            #expect(note.text.characters == "5.1 Daw n̂-lete ta ne")
            #expect(note.reference == reference)
            let markerCategory: BibleTextCategory = mode == .image ? .footnoteImage : .footnoteMarker
            let markerRun = try #require(runs.first { $0.bibleTextCategory == markerCategory })
            #expect(markerRun.link?.scheme == "footnote")
            #expect(markerRun.link?.fragment == note.id)
            #expect(markerRun.bibleReference == reference)
        }
    }

    /// Styles published verse labels and respects verse-number visibility and selection.
    @Test(arguments: [true, false])
    func publishedVerseLabelsFollowVerseNumberVisibility(showsNumbers: Bool) async throws {
        let html = """
        <div><div class="p">
        <span class="yv-v" v="1"></span><span class="yv-vlbl">1</span>Esteri. <span class="vp">1 (a) </span>Erhi. <span class="vp">1 <span class="it">(b)</span></span>Omu.
        <span class="yv-v" v="2"></span><span class="vp">2 (a)</span>Outside range.
        </div></div>
        """
        let reference = BibleReference(versionId: 3953, bookId: "EST", chapter: 5, verse: 1)
        let blocks = try await renderBlocks(html: html, reference: reference, renderVerseNumbers: showsNumbers)
        let block = try #require(blocks.first)
        let text = block.text.asAttributedString
        let labels = text.runs.filter { $0.bibleTextCategory == .verseLabel }
        #expect(labels.map { String(text[$0.range].characters) }.joined() == (showsNumbers ? "1\u{00a0}\u{00a0}1 (a)\u{00a0}\u{00a0}1 (b)\u{00a0}\u{00a0}" : ""))
        for label in labels {
            #expect(label.font == fonts.font(for: .verseNumFont))
            #expect(label.baselineOffset == fonts.verseNumBaselineOffset)
            #expect(label.bibleReference == reference)
        }
        #expect(!block.text.characters.contains("Outside range"))
        #expect(!block.text.characters.contains("2 (a)"))
        if !showsNumbers {
            #expect(block.text.characters == "Esteri. Erhi. Omu. ")
        }
    }

    /// Keeps the title size across inline styles and restores body size for the next paragraph.
    @Test(arguments: ["imte", "imte1", "imte2"])
    func introductionEndTitlesKeepSizeAcrossInlineStyles(blockClass: String) async throws {
        let html = #"<div><div class="\#(blockClass)">Title <span class="it">italic</span> <span class="bd">bold</span> <span class="pn">regular</span></div><div class="p">Body</div></div>"#
        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1)
        let blocks = try await renderBlocks(html: html, reference: reference, renderHeadlines: false)
        let title = try #require(blocks.first)
        let text = title.text.asAttributedString
        let isSubtitle = blockClass == "imte2"
        let font = Font.custom("Times New Roman", fixedSize: fonts.baseSize * (isSubtitle ? 1.3 : 1.6))
        let runs = text.runs
        #expect(title.text.characters == "Title italic bold regular")
        #expect(runs.first?.font == (isSubtitle ? font.italic() : font.weight(.bold)))
        #expect(runs.first { String(text[$0.range].characters).contains("italic") }?.font == font.italic())
        #expect(runs.first { String(text[$0.range].characters).contains("bold") }?.font == font.weight(.bold))
        #expect(runs.last?.font == font)
        #expect(title.alignment == .center)
        #expect(title.marginTop == fonts.baseSize * (isSubtitle ? 0.5 : 1))
        #expect(title.marginBottom == fonts.baseSize * (isSubtitle ? 0.15 : 0.25))
        #expect(blocks.last?.text.asAttributedString.runs.first?.font == fonts.font(for: .font100em))
    }

    /// Retains standalone musical directions with their verse and existing presentation.
    @Test(arguments: ["q1", "qr"])
    func standaloneSelahRetainsTextStyleAndVerse(blockClass: String) async throws {
        let html = #"<div><div class="q1"><span class="yv-v" v="17"></span>Verse text.</div><div class="\#(blockClass)"><span class="qs">higgajon, sela</span></div></div>"#
        let reference = BibleReference(versionId: 328, bookId: "PSA", chapter: 9, verse: 17)
        let blocks = try await renderBlocks(html: html, reference: reference)
        #expect(blocks.map { $0.text.characters } == ["Verse text.", "higgajon, sela"])
        let selah = try #require(blocks.last)
        #expect(selah.alignment == .trailing)
        #expect(selah.firstVerse == 17)
        for run in selah.text.asAttributedString.runs {
            #expect(run.font == fonts.font(for: .font100emItalic))
            #expect(run.bibleReference == reference)
            #expect(run.bibleTextCategory == .scripture)
        }
    }

    /// Retains consecutive directions even when intervening nodes add no text.
    @Test(arguments: ["", #"<span class="yv-n x">Ignored cross-reference</span>"#,
                      #"<span class="yv-n f"><span class="ft">Musical direction</span></span>"#], [false, true])
    func consecutiveSelahSurvivesEmptyPendingText(separator: String, showsNotes: Bool) async throws {
        let html = #"<div><div class="q1"><span class="yv-v" v="16"></span>Verse text.<span class="qs">Higgaion</span>\#(separator)<span class="qs">Selah</span>Continuation.</div></div>"#
        let reference = BibleReference(versionId: 1, bookId: "PSA", chapter: 9, verse: 16)
        let blocks = try await renderBlocks(html: html, reference: reference, footnotesMode: showsNotes ? .letters : .none)
        let directions = blocks.filter { $0.alignment == .trailing }
        #expect(directions.map { $0.text.characters } == ["Higgaion", "Selah"])
        #expect(directions.allSatisfy { $0.firstVerse == 16 })
        #expect(blocks.first?.text.characters == "Verse text.")
        #expect(blocks.last?.text.characters == "Continuation.")
        #expect(blocks.last?.alignment == .leading)
        #expect(!blocks.contains { $0.text.characters.contains("Ignored cross-reference") })
        let notes = blocks.flatMap(\.footnotes)
        #expect(notes.count == (showsNotes && separator.contains("yv-n f") ? 1 : 0))
    }

    /// Omits out-of-range directions and empty spans without emitting empty blocks.
    @Test func selahRespectsVerseSelectionAndDoesNotCreateEmptyBlocks() async throws {
        let html = #"<div><div class="q1"><span class="yv-v" v="1"></span>Excluded first.<span class="qs">Excluded Selah</span></div><div class="q1"><span class="yv-v" v="2"></span><span class="qs"></span><span class="qs">Selected Selah</span></div><div class="q1"><span class="yv-v" v="3"></span><span class="qs">Excluded last</span></div></div>"#
        let reference = BibleReference(versionId: 1, bookId: "PSA", chapter: 9, verse: 2)
        let blocks = try await renderBlocks(html: html, reference: reference)
        #expect(blocks.count == 1)
        let selah = try #require(blocks.first)
        #expect(selah.text.characters == "Selected Selah")
        #expect(selah.firstVerse == 2)
        #expect(selah.alignment == .trailing)
    }

    /// Excludes an earlier verse's direction when extracting only a later verse.
    @Test(arguments: [false, true])
    func selahBeforeSelectedVerseIsExcluded(isStandalone: Bool) async throws {
        let direction = #"<span class="qs">Selah</span>"#
        let firstVerse = isStandalone
            ? #"<div class="q1"><span class="yv-v" v="1"></span>First verse.</div><div class="qr">\#(direction)</div>"#
            : #"<div class="q1"><span class="yv-v" v="1"></span>First verse.\#(direction)</div>"#
        let html = #"<div>\#(firstVerse)<div class="p"><span class="yv-v" v="2"></span>Second verse.</div><div class="p"><span class="yv-v" v="3"></span>Third verse.</div></div>"#
        let chapterReference = BibleReference(versionId: 1, bookId: "PSA", chapter: 9)
        let chapterBlocks = try await renderBlocks(html: html, reference: chapterReference)
        #expect(chapterBlocks.contains { $0.text.characters == "Selah" })
        let selectedReference = BibleReference(versionId: 1, bookId: "PSA", chapter: 9, verse: 3)
        let selectedBlocks = try await renderBlocks(html: html, reference: selectedReference)
        #expect(selectedBlocks.map { $0.text.characters } == ["Third verse."])
        #expect(selectedBlocks.first?.firstVerse == 3)
        #expect(selectedBlocks.first?.text.asAttributedString.runs.allSatisfy {
            $0.bibleReference == selectedReference
        } == true)
    }

    /// Keeps collected directions when a later nested verse marker changes the selection state.
    @Test(arguments: ["", "Verse text."], [1, 2])
    func selahPreservesSelectedTextAcrossNestedVerseBoundary(prefix: String, selectedVerse: Int) async throws {
        let html = #"<div><div class="q1"><span class="yv-v" v="1"></span>\#(prefix)<span class="qs">First direction<span class="yv-v" v="2"></span>Second direction</span>Following verse two.</div></div>"#
        let reference = BibleReference(versionId: 1, bookId: "PSA", chapter: 9, verse: selectedVerse)
        let blocks = try await renderBlocks(html: html, reference: reference)
        let expectedDirection = selectedVerse == 1 ? "First direction" : "Second direction"
        let expectedPrefix = selectedVerse == 1 && !prefix.isEmpty ? [prefix] : []
        let expectedSuffix = selectedVerse == 2 ? ["Following verse two."] : []
        #expect(blocks.map { $0.text.characters } == expectedPrefix + [expectedDirection] + expectedSuffix)
        let direction = try #require(blocks.first { $0.text.characters == expectedDirection })
        #expect(direction.alignment == .trailing)
        #expect(direction.firstVerse == selectedVerse)
        for run in direction.text.asAttributedString.runs {
            #expect(run.bibleReference == reference)
            #expect(run.bibleTextCategory == .scripture)
            #expect(run.font == fonts.font(for: .font100emItalic))
        }
    }

    /// Emits selected prose and its note before an excluded direction without leaking note state.
    @Test func selahFlushPreservesSelectedPrefixAndFootnote() async throws {
        let html = #"<div><div class="q1"><span class="yv-v" v="1"></span>Selected prose<span class="yv-n f"><span class="ft">Selected note</span></span><span class="yv-v" v="2"></span><span class="qs">Excluded direction</span><span class="yv-v" v="1"></span><span class="qs">Selected direction</span></div></div>"#
        let reference = BibleReference(versionId: 1, bookId: "PSA", chapter: 9, verse: 1)
        let blocks = try await renderBlocks(html: html, reference: reference, footnotesMode: .letters)
        #expect(blocks.count == 2)
        let prose = try #require(blocks.first)
        #expect(prose.text.characters.hasPrefix("Selected prose"))
        #expect(prose.alignment == .leading)
        let note = try #require(prose.footnotes.first)
        #expect(prose.footnotes.count == 1)
        #expect(note.text.characters == "Selected note")
        #expect(note.reference == reference)
        let direction = try #require(blocks.last)
        #expect(direction.text.characters == "Selected direction")
        #expect(direction.alignment == .trailing)
        #expect(direction.footnotes.isEmpty)
        #expect(blocks.allSatisfy { $0.firstVerse == 1 })
    }

    /// Preserves the parent layout for isolated directions, inline splits, and following prose.
    @Test(arguments: ["q2", "qr"], ["", "Before"])
    func selahPreservesInheritedLayout(blockClass: String, prefix: String) async throws {
        let reference = BibleReference(versionId: 1, bookId: "PSA", chapter: 9, verse: 1)
        let baseline = try await renderBlocks(
            html: #"<div><div class="\#(blockClass)"><span class="yv-v" v="1"></span>Baseline</div></div>"#,
            reference: reference
        )
        let parent = try #require(baseline.first)
        let html = #"<div><div class="\#(blockClass)"><span class="yv-v" v="1"></span>\#(prefix)<span class="qs">Selah</span>After</div></div>"#
        let blocks = try await renderBlocks(html: html, reference: reference)
        let expectedPrefix = prefix.isEmpty ? [] : [prefix]
        #expect(blocks.map { $0.text.characters } == expectedPrefix + ["Selah", "After"])
        for block in blocks {
            #expect(block.firstLineHeadIndent == parent.firstLineHeadIndent)
            #expect(block.headIndent == parent.headIndent)
            #expect(block.marginTop == parent.marginTop)
            #expect(block.marginBottom == parent.marginBottom)
        }
        let direction = try #require(blocks.first { $0.text.characters == "Selah" })
        #expect(direction.alignment == .trailing)
        #expect(blocks.last?.alignment == parent.alignment)
        #expect(blocks.last?.text.asAttributedString.runs.first?.font == parent.text.asAttributedString.runs.first?.font)
    }

    /// Keeps a note-only direction from attaching collected notes to following prose.
    @Test func selahContainingOnlyFootnoteDoesNotLeakNotes() async throws {
        let html = #"<div><div class="q1"><span class="yv-v" v="1"></span><span class="qs"><span class="yv-n f"><span class="ft">Only note</span></span></span>Following prose</div></div>"#
        let reference = BibleReference(versionId: 1, bookId: "PSA", chapter: 9, verse: 1)
        for mode in [BibleTextFootnoteMode.none, .inline, .letters, .image, .marker] {
            let blocks = try await renderBlocks(html: html, reference: reference, footnotesMode: mode)
            let prose = try #require(blocks.last)
            #expect(prose.text.characters == "Following prose")
            #expect(prose.alignment == .leading)
            #expect(prose.footnotes.isEmpty)
            switch mode {
            case .letters, .image:
                let direction = try #require(blocks.first)
                #expect(direction.alignment == .trailing)
                #expect(direction.footnotes.count == 1)
                #expect(direction.footnotes.first?.text.characters == "Only note")
            case .inline, .marker:
                #expect(blocks.first?.text.characters == "Only note")
                #expect(blocks.allSatisfy { $0.footnotes.isEmpty })
            case .none:
                #expect(blocks.count == 1)
            }
        }
    }

    /// Traverses nested verse markers and preserves lexical styles and following prose.
    @Test func selahTraversesVerseMarkersAndPreservesLexicalFormatting() async throws {
        let html = #"<div><div class="q1"><span class="qs"><span class="yv-v" v="2"></span>Selah <span class="wj">spoken</span> <span class="bd">bold</span></span>Ordinary.</div></div>"#
        let reference = BibleReference(versionId: 1, bookId: "PSA", chapter: 9, verse: 2)
        let blocks = try await renderBlocks(html: html, reference: reference)
        #expect(blocks.map { $0.text.characters } == ["Selah spoken bold", "Ordinary."])
        let selah = try #require(blocks.first)
        #expect(selah.alignment == .trailing)
        let runs = selah.text.asAttributedString.runs
        #expect(runs.allSatisfy { $0.bibleReference == reference })
        let spoken = try #require(runs.first { String(selah.text.asAttributedString[$0.range].characters) == "spoken" })
        #expect(spoken.foregroundColor == .red)
        #expect(spoken.font == fonts.font(for: .font100emItalic))
        let bold = try #require(runs.first { String(selah.text.asAttributedString[$0.range].characters) == "bold" })
        #expect(bold.font == fonts.font(for: .font100em700))
        #expect(blocks.last?.text.asAttributedString.runs.first?.font == fonts.font(for: .font100em))
    }

    private func singleBlock(verseCount: Int) async throws -> BibleTextBlock {
        let html = """
        <div>
            <div class="p">
                \((1...verseCount).map { verse in
                    "<span class=\"yv-v\" v=\"\(verse)\"></span><span class=\"yv-vlbl\">\(verse)</span> Verse \(verse) text."
                }.joined())
            </div>
        </div>
        """
        let reference = BibleReference(
            versionId: defaultVersionId,
            bookId: "GEN",
            chapter: 1,
            verseStart: 1,
            verseEnd: verseCount
        )
        let blocks = try await renderBlocks(html: html, reference: reference)
        #expect(blocks.count == 1)
        return try #require(blocks.first)
    }

    private func hasHeaderContaining(_ blocks: [BibleTextBlock], text: String) -> Bool {
        blocks.contains { block in
            let runs = block.text.asAttributedString.runs[\.bibleTextCategory]
            let hasHeader = runs.contains { $0.0 == .header }
            return hasHeader && block.text.characters.contains(text)
        }
    }

    private func hasScriptureContaining(_ blocks: [BibleTextBlock], text: String) -> Bool {
        blocks.contains { block in
            block.text.characters.contains(text)
        }
    }

    @Test func testHeaderBeforeFirstVerseInRangeIsRendered() async throws {
        let html = """
        <div>
            <div class="yv-h s1"><span>The List</span></div>
            <div class="p">
                <span class="yv-v" v="5"></span>
                <span class="yv-vlbl">5</span>
                Fifth verse text.
            </div>
            <div class="p">
                <span class="yv-v" v="6"></span>
                <span class="yv-vlbl">6</span>
                Sixth verse text.
            </div>
        </div>
        """

        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1, verseStart: 5, verseEnd: 10)

        let blocks = try await renderBlocks(html: html, reference: reference)
        #expect(hasHeaderContaining(blocks, text: "The List"))
        #expect(hasScriptureContaining(blocks, text: "Fifth verse text."))
    }

    @Test func testHeaderInMiddleOfLastVerseInRangeIsRendered() async throws {
        let html = """
        <div>
            <div class="p">
                <span class="yv-v" v="5"></span>
                <span class="yv-vlbl">5</span>
                Part one of verse five.
            </div>
            <div class="yv-h s1"><span>Mid-Verse Header</span></div>
            <div class="p">
                Part two of verse five.
            </div>
        </div>
        """

        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1, verseStart: 1, verseEnd: 5)

        let blocks = try await renderBlocks(html: html, reference: reference)
        #expect(hasHeaderContaining(blocks, text: "Mid-Verse Header"))
        #expect(hasScriptureContaining(blocks, text: "Part one of verse five."))
        #expect(hasScriptureContaining(blocks, text: "Part two of verse five."))
    }

    @Test func testHeaderEmbeddedWithinVerseAfterInlineTextIsRendered() async throws {
        let html = """
        <div>
            <div class="p">
                <span class="yv-v" v="2"></span>
                <span class="yv-vlbl">2</span>
                He said
                <div class="yv-h s1"><span>The Beatitudes</span></div>
                blessed are the poor in spirit.
            </div>
        </div>
        """

        let reference = BibleReference(versionId: defaultVersionId, bookId: "MAT", chapter: 5, verseStart: 2, verseEnd: 2)

        let blocks = try await renderBlocks(html: html, reference: reference)
        #expect(hasHeaderContaining(blocks, text: "The Beatitudes"))
    }

    @Test func testHeaderFollowingVerseTwoIsRenderedForRangeOneToTwo() async throws {
        let html = """
        <div>
            <div class="s1 yv-h">Introduction to the Sermon on the Mount</div>
            <div class="p">
                <span class="yv-v" v="1"></span><span class="yv-vlbl">1</span>
                When Jesus saw the crowds, He went up on the mountain and sat down.
                <span class="yv-v" v="2"></span><span class="yv-vlbl">2</span>
                and he began to teach them.
            </div>
            <div class="s1 yv-h">The Beatitudes</div>
            <div class="m">He said:</div>
            <div class="q1">
                <span class="yv-v" v="3"></span><span class="yv-vlbl">3</span>
                Blessed are the poor in spirit.
            </div>
        </div>
        """

        let reference = BibleReference(versionId: defaultVersionId, bookId: "MAT", chapter: 5, verseStart: 1, verseEnd: 2)

        let blocks = try await renderBlocks(html: html, reference: reference)
        #expect(hasHeaderContaining(blocks, text: "Introduction to the Sermon on the Mount"))
        #expect(hasHeaderContaining(blocks, text: "The Beatitudes"))
        #expect(hasScriptureContaining(blocks, text: "He said:"))
        #expect(!hasScriptureContaining(blocks, text: "Blessed are the poor in spirit."))
    }

    @Test func testHeaderAfterLastVerseInRangeIsNotRendered() async throws {
        let html = """
        <div>
            <div class="p">
                <span class="yv-v" v="5"></span>
                <span class="yv-vlbl">5</span>
                Fifth verse text.
            </div>
            <div class="yv-h s1"><span>Next Section</span></div>
            <div class="p">
                <span class="yv-v" v="6"></span>
                <span class="yv-vlbl">6</span>
                Sixth verse text.
            </div>
        </div>
        """

        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1, verseStart: 1, verseEnd: 5)

        let blocks = try await renderBlocks(html: html, reference: reference)
        #expect(hasScriptureContaining(blocks, text: "Fifth verse text."))
        #expect(!hasHeaderContaining(blocks, text: "Next Section"))
        #expect(!hasScriptureContaining(blocks, text: "Sixth verse text."))
    }

    @Test func testGenesisTwoOneToThreeDoesNotIncludeEndHeader() async throws {
        let html = """
        <div>
            <div class="p">
                <span class="yv-v" v="1"></span><span class="yv-vlbl">1</span>
                Thus the heavens and the earth were completed in all their vast array.
                <span class="yv-v" v="2"></span><span class="yv-vlbl">2</span>
                By the seventh day God had finished the work He had been doing.
                <span class="yv-v" v="3"></span><span class="yv-vlbl">3</span>
                Then God blessed the seventh day and sanctified it.
            </div>
            <div class="s1 yv-h">Man and Woman in the Garden</div>
            <div class="p">
                <span class="yv-v" v="4"></span><span class="yv-vlbl">4</span>
                This is the account of the heavens and the earth when they were created.
            </div>
        </div>
        """

        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 2, verseStart: 1, verseEnd: 3)

        let blocks = try await renderBlocks(html: html, reference: reference)
        #expect(hasScriptureContaining(blocks, text: "Thus the heavens and the earth were completed"))
        #expect(!hasHeaderContaining(blocks, text: "Man and Woman in the Garden"))
        #expect(!hasScriptureContaining(blocks, text: "This is the account of the heavens and the earth"))
    }

    @Test func testHeaderBeforeOutOfRangeVerseIsNotRendered() async throws {
        let html = """
        <div>
            <div class="yv-h s1"><span>Early Section</span></div>
            <div class="p">
                <span class="yv-v" v="3"></span>
                <span class="yv-vlbl">3</span>
                Third verse text.
            </div>
            <div class="p">
                <span class="yv-v" v="5"></span>
                <span class="yv-vlbl">5</span>
                Fifth verse text.
            </div>
        </div>
        """

        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1, verseStart: 5, verseEnd: 10)

        let blocks = try await renderBlocks(html: html, reference: reference)
        #expect(!hasHeaderContaining(blocks, text: "Early Section"))
        #expect(!hasScriptureContaining(blocks, text: "Third verse text."))
        #expect(hasScriptureContaining(blocks, text: "Fifth verse text."))
    }

    @Test func testHeaderIsNotRenderedWhenRenderHeadlinesIsFalse() async throws {
        let html = """
        <div>
            <div class="yv-h s1"><span>Visible Header</span></div>
            <div class="p">
                <span class="yv-v" v="1"></span>
                <span class="yv-vlbl">1</span>
                First verse text.
            </div>
        </div>
        """

        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1, verseStart: 1, verseEnd: 5)

        let blocks = try await renderBlocks(html: html, reference: reference, renderHeadlines: false)
        #expect(!hasHeaderContaining(blocks, text: "Visible Header"))
        #expect(hasScriptureContaining(blocks, text: "First verse text."))
    }

    @Test(arguments: ["q", "q1", "iq", "iq1"])
    func testDefaultPoetryLevelUsesFirstLevelIndent(paragraphClass: String) async throws {
        let html = """
        <div>
            <div class="\(paragraphClass)">
                <span class="yv-v" v="1"></span>
                <span class="yv-vlbl">1</span>
                Poetry text.
            </div>
        </div>
        """
        let reference = BibleReference(versionId: defaultVersionId, bookId: "PSA", chapter: 1, verse: 1)

        let blocks = try await renderBlocks(html: html, reference: reference)
        let poetryBlock = try block(blocks, containingText: "Poetry text.")
        #expect(poetryBlock.firstLineHeadIndent == 0)
        #expect(poetryBlock.headIndent == 2)
    }

    // MARK: - firstVerse (scroll-to-verse support)

    private func block(_ blocks: [BibleTextBlock], containingText text: String) throws -> BibleTextBlock {
        try #require(blocks.first { $0.text.characters.contains(text) })
    }

    @Test func testFirstVerseReflectsBlockVerses() async throws {
        let html = """
        <div>
            <div class="p">
                <span class="yv-v" v="5"></span>
                <span class="yv-vlbl">5</span>
                Fifth verse text.
            </div>
            <div class="p">
                <span class="yv-v" v="6"></span>
                <span class="yv-vlbl">6</span>
                Sixth verse text.
            </div>
        </div>
        """

        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1, verseStart: 5, verseEnd: 10)

        let blocks = try await renderBlocks(html: html, reference: reference)
        #expect(try block(blocks, containingText: "Fifth verse text.").firstVerse == 5)
        #expect(try block(blocks, containingText: "Sixth verse text.").firstVerse == 6)
    }

    @Test func testFirstVerseIsNilForHeaderOnlyBlock() async throws {
        let html = """
        <div>
            <div class="yv-h s1"><span>The List</span></div>
            <div class="p">
                <span class="yv-v" v="1"></span>
                <span class="yv-vlbl">1</span>
                First verse text.
            </div>
        </div>
        """

        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1, verseStart: 1, verseEnd: 5)

        let blocks = try await renderBlocks(html: html, reference: reference)
        let headerBlock = try #require(blocks.first { block in
            block.text.asAttributedString.runs[\.bibleTextCategory].contains { $0.0 == .header }
                && block.text.characters.contains("The List")
        })
        #expect(headerBlock.firstVerse == nil)
    }

    @Test func sameChapterReloadWithdrawsAnchorsUntilVerseViewsReturn() async throws {
        let reference = BibleReference(versionId: defaultVersionId, bookId: "JHN", chapter: 3)
        let blocks = try await renderBlocks(html: """
        <div><div class="p"><span class="yv-v" v="16"></span><span class="yv-vlbl">16</span>Text</div></div>
        """, reference: reference)
        let visible = try #require(ChapterScrollAnchors(blocks: blocks, loadingPhase: nil))
        #expect(visible.blockFirstVerse(forTargetVerse: 16) == 16)
        #expect(ChapterScrollAnchors(blocks: blocks, loadingPhase: .loading) == nil)
        #expect(ChapterScrollAnchors(blocks: blocks, loadingPhase: .failed) == nil)
        #expect(ChapterScrollAnchors(blocks: blocks, loadingPhase: nil) == visible)
    }

    @Test func testFirstVerseOfBlockSpanningMultipleVerses() async throws {
        // A single paragraph carrying two verses reports the first, so a scroll
        // request for either verse resolves to this block's start.
        let html = """
        <div>
            <div class="p">
                <span class="yv-v" v="1"></span>
                <span class="yv-vlbl">1</span>
                First verse text.
                <span class="yv-v" v="2"></span>
                <span class="yv-vlbl">2</span>
                Second verse text.
            </div>
        </div>
        """

        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1, verseStart: 1, verseEnd: 5)

        let blocks = try await renderBlocks(html: html, reference: reference)
        let combined = try block(blocks, containingText: "Second verse text.")
        #expect(combined.firstVerse == 1)

        let firstVerses = blocks.compactMap { $0.firstVerse }
        let layout = ChapterScrollAnchors(chapter: 1, blockFirstVerses: firstVerses)
        #expect(layout.blockFirstVerse(forTargetVerse: 1) == 1)
        #expect(layout.blockFirstVerse(forTargetVerse: 2) == 1)
    }

    @Test func testLongBlockSplitsAtMaximumVerseCount() async throws {
        let block = try await singleBlock(verseCount: 45)
        let footnote = BibleFootnote(
            text: BibleAttributedString("Verse 21 footnote."),
            reference: BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1, verse: 21),
            id: "1"
        )
        let configuredBlock = BibleTextBlock(
            text: block.text,
            chapter: block.chapter,
            firstLineHeadIndent: 4,
            headIndent: 8,
            marginTop: 12,
            marginBottom: 16,
            alignment: .center,
            footnotes: [footnote]
        )

        let splitBlocks = BibleTextView.blocksForDisplay(
            [configuredBlock],
            longBlockCharacterThreshold: 1,
            maximumVerseCount: 20
        )

        #expect(splitBlocks.count == 3)
        #expect(splitBlocks.compactMap(\.firstVerse) == [1, 21, 41])
        #expect(splitBlocks.allSatisfy { $0.chapter == configuredBlock.chapter })
        #expect(splitBlocks.allSatisfy { $0.firstLineHeadIndent == 4 && $0.headIndent == 8 })
        #expect(splitBlocks.allSatisfy { $0.alignment == .center })
        #expect(splitBlocks.map(\.marginTop) == [12, 0, 0])
        #expect(splitBlocks.map(\.marginBottom) == [0, 0, 16])
        #expect(splitBlocks.map(\.footnotes) == [[], [footnote], []])
        #expect(splitBlocks[0].text.characters.contains("Verse 20 text."))
        #expect(!splitBlocks[0].text.characters.contains("Verse 21 text."))
        #expect(splitBlocks[1].text.characters.contains("Verse 40 text."))
        #expect(!splitBlocks[1].text.characters.contains("Verse 41 text."))
        #expect(splitBlocks[2].text.characters.contains("Verse 45 text."))
    }

    @Test func testLongBlockWithRowsRemainsUnchanged() async throws {
        let block = try await singleBlock(verseCount: 45)
        let tableBlock = BibleTextBlock(
            text: block.text,
            chapter: block.chapter,
            firstLineHeadIndent: block.firstLineHeadIndent,
            headIndent: block.headIndent,
            marginTop: block.marginTop,
            marginBottom: block.marginBottom,
            alignment: block.alignment,
            footnotes: block.footnotes,
            rows: [[BibleAttributedString("Cell")]]
        )

        let displayBlocks = BibleTextView.blocksForDisplay(
            [tableBlock],
            longBlockCharacterThreshold: 1,
            maximumVerseCount: 20
        )

        #expect(displayBlocks.map(\.id) == [tableBlock.id])
    }

    @Test func testShortAndAlreadyFormattedBlocksRemainUnchanged() async throws {
        let html = """
        <div>
            <div class="p"><span class="yv-v" v="1"></span>First verse.</div>
            <div class="p"><span class="yv-v" v="2"></span>Second verse.</div>
        </div>
        """
        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1, verseStart: 1, verseEnd: 2)
        let blocks = try await renderBlocks(html: html, reference: reference)

        let alreadyFormattedBlocks = BibleTextView.blocksForDisplay(blocks, longBlockCharacterThreshold: 1)
        let shortSingleBlock = BibleTextView.blocksForDisplay([try #require(blocks.first)], longBlockCharacterThreshold: 1_000)

        #expect(alreadyFormattedBlocks.map(\.id) == blocks.map(\.id))
        #expect(shortSingleBlock.map(\.id) == [blocks[0].id])
    }

    @Test func testAcrosticChapterResolvesTargetVerseToOwningBlock() async throws {
        // Mirrors Psalm 119's shape: stanzas of verses separated by letter
        // headings, rendered as a full chapter. Verse 105 must resolve to its own
        // block, not an earlier one — a regression where headings desynced the
        // recorded verses from block identity landed scrolls on the wrong verse.
        var html = "<div>"
        let stanzas = [(letter: "MEM", start: 97), (letter: "NUN", start: 105), (letter: "SAMEKH", start: 113)]
        for stanza in stanzas {
            html += #"<div class="yv-h s1"><span>\#(stanza.letter)</span></div>"#
            for verse in stanza.start..<(stanza.start + 8) {
                html += #"""
                <div class="p">
                    <span class="yv-v" v="\#(verse)"></span>
                    <span class="yv-vlbl">\#(verse)</span>
                    Verse \#(verse) text.
                </div>
                """#
            }
        }
        html += "</div>"

        let reference = BibleReference(versionId: defaultVersionId, bookId: "PSA", chapter: 119)
        let blocks = try await renderBlocks(html: html, reference: reference)

        let block105 = try block(blocks, containingText: "Verse 105 text.")
        #expect(block105.firstVerse == 105)

        let firstVerses = blocks.compactMap { $0.firstVerse }
        let layout = ChapterScrollAnchors(chapter: 119, blockFirstVerses: firstVerses)
        #expect(layout.blockFirstVerse(forTargetVerse: 105) == 105)
        #expect(layout.blockFirstVerse(forTargetVerse: 100) == 100)
        #expect(layout.blockFirstVerse(forTargetVerse: 113) == 113)
    }

    // MARK: - Phase 2 typography coverage

    @Test(arguments: [
        "cl", "d", "imt", "imt1", "imt2", "imt3", "imt4", "imte", "imte1", "imte2", "iot",
        "is", "is1", "is2", "mr", "ms", "ms1", "ms2", "ms3", "ms4", "mt1", "mt2", "pc", "qc",
        "r", "s", "s1", "s2", "s3", "s4", "sr"
    ])
    func testCenteredAndSectionStylesClearBothInheritedIndents(style: String) {
        let stateIn = BibleVersionRendering.StateIn(
            versionId: defaultVersionId, bookId: "GEN", currentChapter: 1, fromVerse: 1, toVerse: 999,
            renderVerseNumbers: true, renderHeadlines: true, footnotesMode: .none, footnoteMarker: nil,
            textColor: .black, verseNumColor: .gray, wocColor: .red, fonts: fonts
        )
        var stateDown = BibleVersionRendering.StateDown(currentFont: .font100em, textCategory: .scripture, nodeDepth: 0)
        var stateUp = BibleVersionRendering.StateUp(
            rendering: true, firstLineHeadIndent: 3, headIndent: 7,
            versionId: defaultVersionId, bookId: "GEN", chapter: 1, verse: 1
        )

        BibleVersionRenderingStyles.interpretBlockClasses(
            [style], stateIn: stateIn, stateDown: &stateDown, stateUp: &stateUp
        )

        #expect(stateUp.firstLineHeadIndent == 0)
        #expect(stateUp.headIndent == 0)
        #expect(stateDown.alignment == (["s", "s1", "s2", "s3", "s4"].contains(style) ? .leading : .center))
    }

    @Test(arguments: ["mt1", "mt2", "s", "r", "sr"], ["p", "q", "li3", "pi1"])
    func testHeadingAfterIndentedBlockDoesNotInheritIndent(style: String, precedingStyle: String) async throws {
        let html = """
        <div>
          <div class="\(precedingStyle)"><span class="yv-v" v="1"></span>Preceding text</div>
          <div class="\(style)">Heading target</div>
          <div class="p"><span class="yv-v" v="2"></span>Following paragraph</div>
        </div>
        """
        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1)
        let blocks = try await renderBlocks(html: html, reference: reference)
        let preceding = try block(blocks, containingText: "Preceding text")
        let heading = try block(blocks, containingText: "Heading target")
        let following = try block(blocks, containingText: "Following paragraph")

        #expect(preceding.firstLineHeadIndent != 0 || preceding.headIndent != 0)
        #expect(heading.firstLineHeadIndent == 0)
        #expect(heading.headIndent == 0)
        #expect(following.firstLineHeadIndent == 1)
        #expect(following.headIndent == 0)
    }

    private func singleStyledBlock(blockClass: String, text: String = "Styled text") async throws -> BibleTextBlock {
        let html = #"<div><div class="\#(blockClass)">\#(text)</div></div>"#
        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1)
        return try #require(try await renderBlocks(html: html, reference: reference).first)
    }

    private func singleStyledRun(inlineClass: String) async throws -> AttributedString.Runs.Run {
        let html = #"<div><div class="p"><span class="\#(inlineClass)">Styled text</span></div></div>"#
        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1)
        let rendered = try #require(try await renderBlocks(html: html, reference: reference).first)
        return try #require(rendered.text.asAttributedString.runs.first)
    }

    @Test(arguments: ["pi", "pi1", "ipi"])
    func firstLevelIndentedParagraphs(style: String) async throws {
        let paragraph = try await singleStyledBlock(blockClass: style)
        #expect(paragraph.firstLineHeadIndent == 1)
        #expect(paragraph.headIndent == 2)
        #expect(paragraph.marginTop == 0)
        #expect(paragraph.marginBottom == 0.60 * fonts.baseSize)
    }

    @Test func testPhaseTwoBlockAlignmentAndIndentStyles() async throws {
        let closing = try await singleStyledBlock(blockClass: "cls")
        #expect(closing.alignment == .trailing)

        for className in ["li", "lim"] {
            let list = try await singleStyledBlock(blockClass: className)
            #expect(list.firstLineHeadIndent == 0)
            #expect(list.headIndent == 2)
        }

        let quote = try await singleStyledBlock(blockClass: "imq")
        #expect(quote.firstLineHeadIndent == 0)
        #expect(quote.headIndent == 2)
        #expect(quote.marginTop == fonts.baseSize)
        #expect(quote.marginBottom == fonts.baseSize)
    }

    @Test func testPhaseTwoTitleAndSectionStyles() async throws {
        for className in ["imt1", "imt2", "mt1", "mt2", "s"] {
            let heading = try await singleStyledBlock(blockClass: className)
            let categories = heading.text.asAttributedString.runs[\.bibleTextCategory]
            #expect(categories.contains { $0.0 == .header } || className == "s")
        }

        let introTitle = try await singleStyledBlock(blockClass: "imt1")
        #expect(introTitle.alignment == .center)
        #expect(introTitle.marginTop == fonts.baseSize)
        #expect(introTitle.marginBottom == 0.25 * fonts.baseSize)
        #expect(introTitle.text.asAttributedString.runs.first?.font == fonts.font(for: .font117em700))

        let introSubtitle = try await singleStyledBlock(blockClass: "imt2")
        #expect(introSubtitle.alignment == .center)
        #expect(introSubtitle.marginBottom == 0.25 * fonts.baseSize)
        #expect(introSubtitle.text.asAttributedString.runs.first?.font == fonts.font(for: .font108emItalic))

        let majorTitle = try await singleStyledBlock(blockClass: "mt1")
        #expect(majorTitle.alignment == .center)
        #expect(majorTitle.marginTop == 0.25 * fonts.baseSize)
        #expect(majorTitle.marginBottom == 0.50 * fonts.baseSize)

        let secondaryTitle = try await singleStyledBlock(blockClass: "mt2")
        #expect(secondaryTitle.alignment == .center)
        #expect(secondaryTitle.marginBottom == 0.25 * fonts.baseSize)

        let section = try await singleStyledBlock(blockClass: "s")
        #expect(section.marginTop == 0)
        #expect(section.marginBottom == 0.25 * fonts.baseSize)
    }

    @Test func testPhaseTwoInlineFontStyles() async throws {
        let expectedFonts: [(classes: [String], font: BibleTextFontOption)] = [
            (["bd"], .font100em700),
            (["em", "qac", "sig"], .font100emItalic),
            (["fk", "fl"], .font100em500Italic),
            (["va"], .verseNumFont)
        ]

        for expectation in expectedFonts {
            for className in expectation.classes {
                let run = try await singleStyledRun(inlineClass: className)
                #expect(run.font == fonts.font(for: expectation.font))
            }
        }

        let alternateVerseRun = try await singleStyledRun(inlineClass: "va")
        #expect(alternateVerseRun.baselineOffset == fonts.verseNumBaselineOffset)
    }

    @Test func testPhaseTwoTypographyNeutralClassesPreserveText() async throws {
        for className in ["ref", "wg", "wh"] {
            let html = #"<div><div class="p"><span class="\#(className)">Preserved \#(className)</span></div></div>"#
            let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1)
            let blocks = try await renderBlocks(html: html, reference: reference)
            #expect(hasScriptureContaining(blocks, text: "Preserved \(className)"))
        }
    }

    @Test func testPhaseThreeBlockStyles() async throws {
        let fourthLevelTitle = try await singleStyledBlock(blockClass: "imt4")
        #expect(fourthLevelTitle.text.characters == "Styled text")
        #expect(hasHeaderContaining([fourthLevelTitle], text: "Styled text"))
        #expect(fourthLevelTitle.alignment == .center)
        #expect(fourthLevelTitle.text.asAttributedString.runs.first?.font == fonts.font(for: .font100emItalic))
        let thirdLevelTitle = try await singleStyledBlock(blockClass: "imt3")
        #expect(fourthLevelTitle.marginTop == thirdLevelTitle.marginTop)
        #expect(fourthLevelTitle.marginBottom == thirdLevelTitle.marginBottom)
        let thirdLevelOutline = try await singleStyledBlock(blockClass: "io3")
        let fourthLevelOutline = try await singleStyledBlock(blockClass: "io4")
        #expect(fourthLevelOutline.headIndent == thirdLevelOutline.headIndent + 1)

        let introductionTitle = try await singleStyledBlock(blockClass: "imt3")
        #expect(introductionTitle.text.characters == "Styled text")
        #expect(hasHeaderContaining([introductionTitle], text: "Styled text"))

        let introductionHeading = try await singleStyledBlock(blockClass: "is1")
        #expect(introductionHeading.alignment == .center)
        #expect(introductionHeading.marginTop == 0.50 * fonts.baseSize)
        #expect(introductionHeading.marginBottom == 0.50 * fonts.baseSize)
        #expect(introductionHeading.text.asAttributedString.runs.first?.font == fonts.font(for: .font117em700))

        let listHeader = try await singleStyledBlock(blockClass: "lh")
        #expect(listHeader.firstLineHeadIndent == 1)
        #expect(listHeader.marginTop == 0.50 * fonts.baseSize)

        let letterOpening = try await singleStyledBlock(blockClass: "po")
        #expect(letterOpening.firstLineHeadIndent == 1)
        #expect(letterOpening.marginTop == 0.25 * fonts.baseSize)
        #expect(letterOpening.marginBottom == 0.25 * fonts.baseSize)

        let parallelReferences = try await singleStyledBlock(blockClass: "r")
        #expect(parallelReferences.alignment == .center)
        #expect(parallelReferences.marginBottom == 0.25 * fonts.baseSize)
        #expect(parallelReferences.text.asAttributedString.runs.first?.font == fonts.font(for: .font100emItalic))

        let sectionRange = try await singleStyledBlock(blockClass: "sr")
        #expect(sectionRange.alignment == .center)
        #expect(sectionRange.marginBottom == 0.25 * fonts.baseSize)
        #expect(sectionRange.text.asAttributedString.runs.first?.font == fonts.font(for: .font100em500))

        let outlineLevelOne = try await singleStyledBlock(blockClass: "io1")
        let outlineLevelTwo = try await singleStyledBlock(blockClass: "io2")
        #expect(outlineLevelOne.headIndent == 2)
        #expect(outlineLevelTwo.headIndent == 3)
    }

    @Test func testPhaseThreeInlineStyles() async throws {
        let listTotal = try await singleStyledRun(inlineClass: "litl")
        #expect(listTotal.font == fonts.font(for: .font100emItalic))

        let properName = try await singleStyledRun(inlineClass: "pn")
        #expect(properName.font == fonts.font(for: .font100em))
    }

    @Test(arguments: ["r yv-h", "yv-h r"])
    func testParallelReferenceHeadingUsesOverrideWeight(blockClass: String) async throws {
        let heading = try await singleStyledBlock(blockClass: blockClass)
        #expect(heading.text.asAttributedString.runs.first?.font == fonts.font(for: .font100em500Italic))
        #expect(heading.alignment == .center)
        #expect(heading.firstLineHeadIndent == 0)
        #expect(heading.headIndent == 0)
    }

    @Test func testPhaseThreeTypographyNeutralClassesPreserveText() async throws {
        for className in ["ior", "xta"] {
            let html = #"<div><div class="p"><span class="\#(className)">Preserved \#(className)</span></div></div>"#
            let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1)
            let blocks = try await renderBlocks(html: html, reference: reference)
            #expect(hasScriptureContaining(blocks, text: "Preserved \(className)"))
        }
    }

    @Test func testAdditionalFootnoteParagraphPreservesParagraphBreak() async throws {
        let html = """
        <div><div class="p">
            <span class="yv-v" v="1"></span><span class="yv-vlbl">1</span>
            Verse text.<span class="yv-n f"><span class="ft">First paragraph.</span><span class="fp">Second paragraph.</span></span>
        </div></div>
        """
        let reference = BibleReference(versionId: defaultVersionId, bookId: "GEN", chapter: 1, verse: 1)
        let blocks = try await renderBlocks(html: html, reference: reference, footnotesMode: .letters)
        let footnote = try #require(blocks.first?.footnotes.first)
        #expect(footnote.text.characters == "First paragraph.\nSecond paragraph.")
    }

    @Test func testInlineQuotationReferenceIsVisibleAndItalic() async throws {
        let html = """
        <div><div class="p">
            <span class="yv-v" v="1"></span><span class="yv-vlbl">1</span>
            Quoted scripture<span class="rq"> (Deuteronomy 19:15)</span>
        </div></div>
        """
        let reference = BibleReference(versionId: defaultVersionId, bookId: "2CO", chapter: 13, verse: 1)
        let block = try #require(try await renderBlocks(html: html, reference: reference).first)
        #expect(block.text.characters.contains("(Deuteronomy 19:15)"))
        let referenceRun = try #require(block.text.asAttributedString.runs.first { run in
            String(block.text.asAttributedString[run.range].characters).contains("Deuteronomy")
        })
        #expect(referenceRun.font == fonts.font(for: .font083emItalic))
    }
}
