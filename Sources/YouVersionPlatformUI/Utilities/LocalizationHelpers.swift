import Foundation

public extension String {
    static func localized(_ key: String) -> String {
        let value = NSLocalizedString(key, tableName: "Localizable", bundle: Bundle.YouVersionUIBundle, comment: "")
        guard value.isEmpty, let englishBundle = Bundle.YouVersionUIEnglishBundle else {
            return value
        }
        return NSLocalizedString(key, tableName: "Localizable", bundle: englishBundle, comment: "")
    }
}

extension String {
    private static let pendingSyncFallbacks = [
        "audio.expandControls": "Expand audio controls",
        "audio.collapseControls": "Collapse audio controls",
        "audio.dramatizedNarrator": "{{narrator}} (Dramatized)",
        "audio.verseIndicator": "Verse {{verse}}",
        "audio.versesIndicator": "Verses {{verses}}"
    ]

    /// Uses the existing English defaults until localization sync #329 reaches this branch.
    package static func localizedPendingSync(_ key: String) -> String {
        let value = localized(key)
        return value == key || value.isEmpty ? pendingSyncFallbacks[key] ?? value : value
    }
}

private extension Bundle {
    static let YouVersionUIEnglishBundle: Bundle? = Bundle.YouVersionUIBundle
        .path(forResource: "en", ofType: "lproj")
        .flatMap { Bundle(path: $0) }
}
