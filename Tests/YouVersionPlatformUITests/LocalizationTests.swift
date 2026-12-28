import Foundation
import Testing
import YouVersionPlatformUI

@Suite struct LocalizationTests {
    @Test
    func englishDefaultCancelIsTranslated() {
        let value = localizedString(forKey: "cancel", languageCode: "en")

        #expect(value == "Cancel")
        #expect(value != "cancel")
    }

    @Test
    func germanStringsAreTranslated() {
        #expect(
            localizedString(forKey: "cancel", languageCode: "de") == "Abbrechen"
        )
        #expect(
            localizedString(forKey: "booksHeading", languageCode: "de") == "Bücher"
        )
    }

    @Test
    func frenchAndSpanishMexicoCancelAreTranslated() {
        #expect(
            localizedString(forKey: "cancel", languageCode: "fr") == "Annuler"
        )
        #expect(
            localizedString(forKey: "cancel", languageCode: "es-MX") == "Cancelar"
        )
    }

    @Test
    func germanSignInButtonFormatStringInsertsAppName() {
        let format = localizedString(forKey: "signIn.button.full", languageCode: "de")
        let value = String(format: format, "YouVersion")

        #expect(value == "Mit YouVersion anmelden")
    }

    @Test
    func youVersionUIBundleContainsExpectedLocalizations() {
        for languageCode in ["de", "fr", "es-MX"] {
            #expect(
                localizedString(forKey: "cancel", languageCode: languageCode) != "cancel"
            )
        }
    }

    /// Confirms the YPE-6072 failure and retry strings resolve in English.
    @Test
    func requestFailureCopyIsAvailableInEnglish() {
        #expect(
            localizedString(forKey: "generic.requestErrorBody", languageCode: "en") ==
                "This request can’t be completed right now."
        )
        #expect(localizedString(forKey: "retry", languageCode: "en") == "Retry")
        #expect(localizedString(forKey: "error", languageCode: "en") == "Error")
    }

    @Test
    func genericOkIsTranslatedInEnglish() {
        #expect(
            localizedString(forKey: "ok", languageCode: "en") == "OK"
        )
    }

    /// Confirms the shared suggested key resolves in English.
    @Test
    func genericSuggestedIsTranslatedInEnglish() {
        #expect(
            localizedString(forKey: "suggested", languageCode: "en") == "Suggested"
        )
    }

    /// Confirms every translated localization of `signInParagraph` preserves the `{{appName}}` token.
    @Test
    func signInParagraphKeepsAppNameTokenInAllLocalizations() {
        let languageCodes = Bundle.YouVersionUIBundle.localizations.filter { $0 != "Base" }
        var translatedCount = 0

        for languageCode in languageCodes {
            let template = localizedString(forKey: "signInParagraph", languageCode: languageCode)
            if template.isEmpty {
                continue
            }
            translatedCount += 1
            #expect(template != "signInParagraph", "\(languageCode) is missing signInParagraph")
            #expect(template.contains("{{appName}}"), "\(languageCode) template is missing {{appName}}")
        }

        #expect(translatedCount > 1)
    }

    /// Confirms every translated localization of `allLanguagesTab` preserves the `{{count}}` token.
    @Test
    func allLanguagesTabKeepsCountTokenInAllLocalizations() {
        let languageCodes = Bundle.YouVersionUIBundle.localizations.filter { $0 != "Base" }
        var translatedCount = 0

        for languageCode in languageCodes {
            let template = localizedString(forKey: "allLanguagesTab", languageCode: languageCode)
            if template.isEmpty {
                continue
            }
            translatedCount += 1
            #expect(template != "allLanguagesTab", "\(languageCode) is missing allLanguagesTab")
            #expect(template.contains("{{count}}"), "\(languageCode) template is missing {{count}}")
        }

        #expect(translatedCount > 1)
    }
}

private func localizedString(
    forKey key: String,
    languageCode: String,
    bundle: Bundle = .YouVersionUIBundle
) -> String {
    if let lprojPath = bundle.path(forResource: languageCode, ofType: "lproj"),
       let localizedBundle = Bundle(path: lprojPath) {
        return localizedBundle.localizedString(forKey: key, value: nil, table: "Localizable")
    }

    if let value = stringCatalogLocalizedString(forKey: key, languageCode: languageCode, bundle: bundle) {
        return value
    }

    Issue.record("Missing \(languageCode) localization for \(key) in \(bundle.bundlePath)")
    return key
}

private func stringCatalogLocalizedString(
    forKey key: String,
    languageCode: String,
    bundle: Bundle
) -> String? {
    guard let url = bundle.url(forResource: "Localizable", withExtension: "xcstrings") else {
        return nil
    }

    do {
        let data = try Data(contentsOf: url)
        guard let catalog = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let strings = catalog["strings"] as? [String: Any],
              let entry = strings[key] as? [String: Any],
              let localizations = entry["localizations"] as? [String: Any],
              let localization = localizations[languageCode] as? [String: Any],
              let stringUnit = localization["stringUnit"] as? [String: Any],
              let value = stringUnit["value"] as? String else {
            return nil
        }
        return value
    } catch {
        Issue.record("Unable to read Localizable.xcstrings in \(bundle.bundlePath): \(error)")
        return nil
    }
}
