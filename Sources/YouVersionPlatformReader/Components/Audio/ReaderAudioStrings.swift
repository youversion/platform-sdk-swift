import Foundation
import YouVersionPlatformUI

enum ReaderAudioStrings {
    // Use the source English values during development while the shared localization catalog syncs.
    static var expandControls: String {
        String(localized: "audio.expandControls", defaultValue: "Expand audio controls", bundle: .YouVersionUIBundle)
    }

    static var collapseControls: String {
        String(localized: "audio.collapseControls", defaultValue: "Collapse audio controls", bundle: .YouVersionUIBundle)
    }

    static var switchNarrator: String {
        String(localized: "audio.switchNarrator", defaultValue: "Switch Narrator", bundle: .YouVersionUIBundle)
    }

    static var dramatizedNarrator: String {
        String(
            localized: "audio.dramatizedNarrator",
            defaultValue: "{{narrator}} (Dramatized)",
            bundle: .YouVersionUIBundle
        )
    }

    static var verseIndicator: String {
        String(localized: "audio.verseIndicator", defaultValue: "Verse {{verse}}", bundle: .YouVersionUIBundle)
    }

    static var versesIndicator: String {
        String(localized: "audio.versesIndicator", defaultValue: "Verses {{verses}}", bundle: .YouVersionUIBundle)
    }

    static var sleepTimer: String {
        String(localized: "audio.sleepTimer", defaultValue: "Sleep Timer", bundle: .YouVersionUIBundle)
    }

    static var sleepTimerOff: String {
        String(localized: "audio.sleepTimerOff", defaultValue: "Off", bundle: .YouVersionUIBundle)
    }
}
