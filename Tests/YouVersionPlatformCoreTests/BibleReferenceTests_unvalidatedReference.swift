@testable import YouVersionPlatformCore
import Testing

// MARK: - Test unvalidatedReference()

@Test
func testUnvalidatedReference_singleVerse() throws {
    let ref = try #require(BibleReference.unvalidatedReference(with: "GEN.1.3", versionId: 1))
    let expected = BibleReference(versionId: 1, bookId: "GEN", chapter: 1, verseStart: 3, verseEnd: 3)
    #expect(ref == expected)
}

@Test
func testUnvalidatedReference_verseRange() throws {
    let ref = try #require(BibleReference.unvalidatedReference(with: "GEN.1.3-5", versionId: 1))
    let expected = BibleReference(versionId: 1, bookId: "GEN", chapter: 1, verseStart: 3, verseEnd: 5)
    #expect(ref == expected)
}

@Test
func testUnvalidatedReference_fullRangeWithChapter() throws {
    let ref = try #require(BibleReference.unvalidatedReference(with: "GEN.1.3-1.5", versionId: 1))
    let expected = BibleReference(versionId: 1, bookId: "GEN", chapter: 1, verseStart: 3, verseEnd: 5)
    #expect(ref == expected)
}

@Test
func testUnvalidatedReference_fullRangeWithBook() throws {
    let ref = try #require(BibleReference.unvalidatedReference(with: "GEN.1.3-GEN.1.5", versionId: 1))
    let expected = BibleReference(versionId: 1, bookId: "GEN", chapter: 1, verseStart: 3, verseEnd: 5)
    #expect(ref == expected)
}

/// Rejects different chapter endpoints before they can be reinterpreted as a single-chapter passage.
@Test(arguments: ["GEN.1.3-GEN.2.5", "GEN.1.3-2.5", "GEN.1-2", "GEN.2.3-1.5", "GEN.2-1"])
func testUnvalidatedReference_crossChapterRange(passageID: String) {
    #expect(BibleReference.unvalidatedReference(with: passageID, versionId: 1) == nil)
}

@Test
func testUnvalidatedReference_invalidBookMismatch() {
    let ref = BibleReference.unvalidatedReference(with: "GEN.1.3-EXO.1.5", versionId: 1)
    #expect(ref == nil)
}

@Test
func testUnvalidatedReference_invalidVerseOrder() {
    let ref = BibleReference.unvalidatedReference(with: "GEN.1.5-3", versionId: 1)
    #expect(ref == nil)
}

/// A repeated chapter endpoint still denotes the entire chapter.
@Test(arguments: ["GEN.1", "GEN.1-1"])
func testUnvalidatedReference_chapterOnly(passageID: String) throws {
    let ref = try #require(BibleReference.unvalidatedReference(with: passageID, versionId: 1))
    let expected = BibleReference(versionId: 1, bookId: "GEN", chapter: 1)
    #expect(ref == expected)
    #expect(ref.verseStart == nil)
    #expect(ref.verseEnd == nil)
    // A chapter-level reference should overlap any verse within that chapter
    let verse5 = BibleReference(versionId: 1, bookId: "GEN", chapter: 1, verse: 5)
    #expect(ref.overlaps(with: verse5))
}


