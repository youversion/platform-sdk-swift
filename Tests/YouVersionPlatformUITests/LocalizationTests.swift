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

    @Test(arguments: [
        ("notesVerseIndicatorAccessibilityLabel", "{{verse}}"),
        ("notesAddedNoteOnPassage", "{{passage}}")
    ])
    func notesPlaceholdersArePreservedInAllTranslations(key: String, placeholder: String) {
        let languageCodes = availableLanguageCodes(forKey: key)
        #expect(languageCodes.contains("en"))

        let englishTemplate = localizedString(forKey: key, languageCode: "en")
        #expect(englishTemplate.contains(placeholder))

        for languageCode in languageCodes {
            let template = localizedString(forKey: key, languageCode: languageCode)
            if template.isEmpty {
                continue
            }
            #expect(
                template.contains(placeholder),
                "Missing \(placeholder) in \(languageCode) translation for \(key): \(template)"
            )
        }
    }
}

private func availableLanguageCodes(
    forKey key: String,
    bundle: Bundle = .YouVersionUIBundle
) -> [String] {
    if bundle.path(forResource: "en", ofType: "lproj") != nil {
        return bundle.localizations.filter { $0 != "Base" }.sorted()
    }

    if let localizations = stringCatalogLocalizations(forKey: key, bundle: bundle) {
        return localizations.keys.sorted()
    }

    return []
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
    guard let localizations = stringCatalogLocalizations(forKey: key, bundle: bundle),
          let localization = localizations[languageCode] as? [String: Any],
          let stringUnit = localization["stringUnit"] as? [String: Any],
          let value = stringUnit["value"] as? String else {
        return nil
    }
    return value
}

private func stringCatalogLocalizations(
    forKey key: String,
    bundle: Bundle
) -> [String: Any]? {
    guard let url = bundle.url(forResource: "Localizable", withExtension: "xcstrings") else {
        return nil
    }

    do {
        let data = try Data(contentsOf: url)
        guard let catalog = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let strings = catalog["strings"] as? [String: Any],
              let entry = strings[key] as? [String: Any],
              let localizations = entry["localizations"] as? [String: Any] else {
            return nil
        }
        return localizations
    } catch {
        Issue.record("Unable to read Localizable.xcstrings in \(bundle.bundlePath): \(error)")
        return nil
    }
}
