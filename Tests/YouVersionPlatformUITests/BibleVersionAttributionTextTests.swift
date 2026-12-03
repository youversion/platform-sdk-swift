import Testing
@testable import YouVersionPlatformCore
@testable import YouVersionPlatformUI

@Suite struct BibleVersionAttributionTextTests {
    @Test func attributionTextPrefersCopyrightOverPromotionalContent() {
        let version = makeVersion(copyright: "© Publisher", promotionalContent: "Promo")

        #expect(version.attributionText == "© Publisher")
    }

    @Test func attributionTextFallsBackToPromotionalContentWhenCopyrightIsBlank() {
        let version = makeVersion(copyright: " \n", promotionalContent: "Promo")

        #expect(version.attributionText == "Promo")
    }

    @Test func attributionTextIsNilWhenBothAreMissing() {
        let version = makeVersion(copyright: nil, promotionalContent: "")

        #expect(version.attributionText == nil)
    }

    // MARK: -

    private func makeVersion(copyright: String?, promotionalContent: String?) -> BibleVersion {
        BibleVersion(
            id: 111,
            abbreviation: "NIV",
            promotionalContent: promotionalContent,
            copyright: copyright,
            languageTag: "en",
            localizedAbbreviation: nil,
            localizedTitle: nil,
            readerFooter: nil,
            readerFooterUrl: nil,
            title: nil,
            organizationId: nil,
            bookCodes: nil,
            books: nil,
            textDirection: nil
        )
    }
}
