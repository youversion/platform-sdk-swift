import Foundation
import YouVersionPlatformUI

enum ReaderAudioStrings {
    // Use the source English values during development while the shared localization catalog syncs.
    static var switchNarrator: String {
        String(localized: "audio.switchNarrator", defaultValue: "Switch Narrator", bundle: .YouVersionUIBundle)
    }

    static var sleepTimer: String {
        String(localized: "audio.sleepTimer", defaultValue: "Sleep Timer", bundle: .YouVersionUIBundle)
    }

    static var sleepTimerOff: String {
        String(localized: "audio.sleepTimerOff", defaultValue: "Off", bundle: .YouVersionUIBundle)
    }
}
