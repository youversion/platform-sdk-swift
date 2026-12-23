import Foundation
import Testing
@testable import YouVersionPlatformCore

struct BibleVersionTests {

    private static let version: BibleVersion = {
        guard let url = Bundle.module.url(forResource: "bible_206", withExtension: "json") else {
            fatalError("Missing bible_206.json fixture in test bundle")
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(BibleVersion.self, from: data)
        } catch {
            fatalError("Failed to decode bible_206.json: \(error)")
        }
    }()

    private static let canonicalBookIds = Set(version.books?.filter { $0.isCanonical }.map(\.id) ?? [])

    @Test
    func decodesCoreMetadata() throws {
        let version = Self.version
        #expect(version.id == 206)
        #expect(version.abbreviation == "engWEBUS")
        #expect(version.localizedAbbreviation == "WEBUS")
        #expect(version.title == "World English Bible, American English Edition, without Strong's Numbers")
        #expect(version.localizedTitle == "World English Bible, American English Edition, without Strong's Numbers")
        #expect(version.languageTag == "en")
        #expect(version.bookIds.count == 80)
        let bookCodes = try #require(version.bookCodes)
        #expect(bookCodes == version.bookIds)
        #expect(bookCodes.first == "GEN")
        #expect(bookCodes.last == "REV")
        #expect(version.copyright == "PUBLIC DOMAIN (not copyrighted)")
        #expect(version.promotionalContent == "This Public Domain Bible text is courtesy of eBible.org.")
    }

    @Test(arguments: [
        ("GEN", true),
        ("gen", true),
        ("jHn", true),
        ("jhn", true),
        ("rev", true),
        ("GAN", false),
        ("REEV", false),
        ("R", false)
    ])
    func bookIdValidation(bookId: String, isValid: Bool) {
        let normalizedBookId = bookId.uppercased()
        #expect(Self.canonicalBookIds.contains(normalizedBookId) == isValid)
    }

    @Test
    func decodesBooks() throws {
        let books = try #require(Self.version.books)
        #expect(books.count == 80)
        let genesis = try #require(books.first { $0.id == "GEN" })
        #expect(genesis.abbreviation == "Gen")
        #expect(genesis.title == "Genesis")
        let revelation = try #require(books.first { $0.id == "REV" })
        #expect(revelation.abbreviation == "Rev")
        #expect(revelation.chapters?.last?.title == "22")
    }

    @Test(arguments: [
        ("GEN", "Genesis", "Gen", 50, "GEN.1"),
        ("PSA", "Psalms", "Psa", 150, "PSA.1"),
        ("REV", "Revelation", "Rev", 22, "REV.1")
    ])
    func bookMetadata(
        bookId: String,
        expectedTitle: String,
        expectedAbbreviation: String,
        expectedChapterCount: Int,
        expectedFirstChapterId: String
    ) throws {
        let book = try #require(Self.version.book(with: bookId))
        #expect(book.title == expectedTitle)
        #expect(book.abbreviation == expectedAbbreviation)
        let chapters = try #require(book.chapters)
        #expect(chapters.count == expectedChapterCount)
        #expect(chapters.first?.passageId == expectedFirstChapterId)
        let labels = Self.version.chapterLabels(bookId)
        #expect(labels.count == expectedChapterCount)
        #expect(labels.first == "1")
        #expect(labels.last == String(expectedChapterCount))
    }

    @Test
    func referenceTrimsWhitespace() throws {
        let reference = try #require(Self.version.reference(with: "  GEN.1.5  "))
        #expect(reference.bookId == "GEN")
        #expect(reference.chapter == 1)
        #expect(reference.verseStart == 5)
    }

    @Test
    func referenceMergesAdjacentVersesSeparatedByPlus() throws {
        let reference = try #require(Self.version.reference(with: "GEN.1.1+GEN.1.2"))
        #expect(reference.bookId == "GEN")
        #expect(reference.chapter == 1)
        #expect(reference.verseStart == 1)
        #expect(reference.verseEnd == 2)
    }

    /// A cross-chapter segment is invalid on its own and skipped in a list.
    @Test
    func referenceRejectsCrossChapterSegment() {
        #expect(Self.version.reference(with: "GEN.2.1-3.2") == nil)
        #expect(Self.version.reference(with: "GEN.1.1+GEN.2.1-3.2") == Self.version.reference(with: "GEN.1.1"))
    }

    @Test
    func referenceSkipsInvalidSegments() throws {
        let reference = try #require(Self.version.reference(with: "GEN.3.7+GAN.3.8+GEN.3.8"))
        #expect(reference.bookId == "GEN")
        #expect(reference.chapter == 3)
        #expect(reference.verseStart == 7)
        #expect(reference.verseEnd == 8)
    }

    @Test
    func referenceReturnsNilWhenAllSegmentsInvalid() {
        #expect(Self.version.reference(with: "GAN.1.1+GAN.1.2") == nil)
    }

    @Test
    func bookIdsFallsBackToBibleBooksWhenBookCodesAreMissing() {
        let version = Self.versionWithBookCodes(nil)
        #expect(version.bookIds == ["GEN", "EXO"])
    }

    @Test
    func bookIdsFallsBackToBibleBooksWhenBookCodesAreEmpty() {
        let version = Self.versionWithBookCodes([])
        #expect(version.bookIds == ["GEN", "EXO"])
    }

    @Test
    func emptyBookMetadataReturnsEmptyLookups() {
        let version = Self.versionWithoutBookMetadata
        #expect(version.bookIds.isEmpty)
        #expect(version.book(with: "GEN") == nil)
        #expect(version.reference(with: "GEN.1.1") == nil)
        #expect(version.chapterLabels("GEN").isEmpty)
    }

    @Test
    func chapterLabelsReturnsEmptyForUnknownBook() {
        #expect(Self.version.chapterLabels("GAN").isEmpty)
    }

    @Test
    func textDirectionDeterminesRightToLeftLayout() {
        #expect(Self.versionWithTextDirection("rtl").isRightToLeft)
        #expect(!Self.versionWithTextDirection("ltr").isRightToLeft)
        #expect(!Self.versionWithTextDirection(nil).isRightToLeft)
    }

    @Test
    func equalityAndHashingUseVersionId() {
        let original = Self.versionWithId(206, title: "Original")
        let renamed = Self.versionWithId(206, title: "Renamed")
        let different = Self.versionWithId(111, title: "Original")

        #expect(original == renamed)
        #expect(original != different)
        #expect(Set([original, renamed, different]).count == 2)
    }

    private static var versionWithoutBookMetadata: BibleVersion {
        BibleVersion(
            id: 206,
            abbreviation: "WEBUS",
            promotionalContent: nil,
            copyright: nil,
            languageTag: "en",
            localizedAbbreviation: "WEBUS",
            localizedTitle: "World English Bible",
            readerFooter: nil,
            readerFooterUrl: nil,
            title: "World English Bible",
            organizationId: nil,
            bookCodes: nil,
            books: nil,
            textDirection: "ltr"
        )
    }

    private static func versionWithBookCodes(_ bookCodes: [String]?) -> BibleVersion {
        BibleVersion(
            id: 206,
            abbreviation: "WEBUS",
            promotionalContent: nil,
            copyright: nil,
            languageTag: "en",
            localizedAbbreviation: "WEBUS",
            localizedTitle: "World English Bible",
            readerFooter: nil,
            readerFooterUrl: nil,
            title: "World English Bible",
            organizationId: nil,
            bookCodes: bookCodes,
            books: [
                Self.book(id: "GEN", title: "Genesis", abbreviation: "Gen"),
                Self.book(id: "EXO", title: "Exodus", abbreviation: "Exo")
            ],
            textDirection: "ltr"
        )
    }

    private static func book(id: String, title: String, abbreviation: String) -> BibleBook {
        BibleBook(
            id: id,
            title: title,
            fullTitle: nil,
            abbreviation: abbreviation,
            canon: "ot",
            chapters: [BibleChapter(id: "1", passageId: "\(id).1", title: "1", verses: nil)],
            intro: nil
        )
    }

    private static func versionWithTextDirection(_ textDirection: String?) -> BibleVersion {
        BibleVersion(
            id: 206,
            abbreviation: "WEBUS",
            promotionalContent: nil,
            copyright: nil,
            languageTag: "en",
            localizedAbbreviation: "WEBUS",
            localizedTitle: "World English Bible",
            readerFooter: nil,
            readerFooterUrl: nil,
            title: "World English Bible",
            organizationId: nil,
            bookCodes: ["GEN"],
            books: nil,
            textDirection: textDirection
        )
    }

    private static func versionWithId(_ id: Int, title: String) -> BibleVersion {
        BibleVersion(
            id: id,
            abbreviation: "WEBUS",
            promotionalContent: nil,
            copyright: nil,
            languageTag: "en",
            localizedAbbreviation: "WEBUS",
            localizedTitle: title,
            readerFooter: nil,
            readerFooterUrl: nil,
            title: title,
            organizationId: nil,
            bookCodes: ["GEN"],
            books: nil,
            textDirection: "ltr"
        )
    }

}
