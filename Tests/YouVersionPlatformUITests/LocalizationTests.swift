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
        ("notesPreviouslySaved", "Previously Saved"),
        ("notesReplaceTitle", "Replace unsaved changes?"),
        ("notesReplaceMessage", "Your unsaved changes will be discarded when you open this saved note."),
        ("notesReplace", "Replace"),
        ("notesDelete", "Delete"),
        ("notesDeleteTitle", "Delete saved note?"),
        ("notesDeleteMessage", "This note will be permanently deleted. Your unsaved note text will be kept."),
        ("notesSave", "Save"),
        ("notesPrivate", "Private"),
        ("notesPublic", "Public"),
        ("notesPlaceholder", "Add Note…"),
        ("notesDiscardTitle", "Discard note?"),
        ("notesDiscardMessage", "Your note hasn’t been saved. Discard your changes?"),
        ("notesDiscard", "Discard"),
        ("notesVerseIndicatorAccessibilityLabel", "Notes {{verse}}")
    ])
    func notesKeysResolveInEnglishAndRuntime(key: String, expected: String) {
        #expect(localizedString(forKey: key, languageCode: "en") == expected)
        let runtimeValue = String.localized(key)
        #expect(runtimeValue != key)
        #expect(!runtimeValue.isEmpty)
    }

    @Test(arguments: ["en", "es-MX", "ig"])
    func notesVerseIndicatorKeepsPlaceholderInTranslations(languageCode: String) {
        let template = localizedString(forKey: "notesVerseIndicatorAccessibilityLabel", languageCode: languageCode)
        #expect(template.contains("{{verse}}"))
    }

    @Test(arguments: [
        ("back", "Back"),
        ("retry", "Retry")
    ])
    func sharedGenericKeysForVideoViewsResolveInEnglishAndRuntime(key: String, expected: String) {
        #expect(localizedString(forKey: key, languageCode: "en") == expected)
        let runtimeValue = String.localized(key)
        #expect(runtimeValue != key)
        #expect(!runtimeValue.isEmpty)
    }

    @Test(arguments: ["en", "de", "fr", "es-MX", "ar"])
    func sharedGenericKeysForVideoViewsAreTranslatedAcrossSampleAppLocales(languageCode: String) {
        for key in ["back", "retry"] {
            let value = localizedString(forKey: key, languageCode: languageCode)
            #expect(!value.isEmpty, "Expected non-empty translation for \(key) in \(languageCode)")
            #expect(value != key, "Expected translated value rather than raw key for \(key) in \(languageCode)")
        }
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
