import YouVersionPlatformUI

enum NoteStrings {
    static let tag = String(localized: "notesTag", defaultValue: "Tag", bundle: .YouVersionUIBundle)
    static let tags = String(localized: "notesTags", defaultValue: "Tags", bundle: .YouVersionUIBundle)
    static let addTag = String(localized: "notesAddTag", defaultValue: "Add Tag", bundle: .YouVersionUIBundle)
    static let previouslySaved = String.localized("notesPreviouslySaved")
    // TODO: Use the shared key when its placeholder and translations describe a passage.
    static let addedNote = "You added a note on %@"
    static let replaceTitle = String.localized("notesReplaceTitle")
    static let replaceMessage = String.localized("notesReplaceMessage")
    static let replace = String.localized("notesReplace")
    static let delete = String.localized("notesDelete")
    static let deleteTitle = String.localized("notesDeleteTitle")
    static let deleteMessage = String.localized("notesDeleteMessage")
    static let save = String.localized("notesSave")
    static let privateVisibility = String.localized("notesPrivate")
    static let publicVisibility = String.localized("notesPublic")
    static let placeholder = String.localized("notesPlaceholder")
    static let discardTitle = String.localized("notesDiscardTitle")
    static let discardMessage = String.localized("notesDiscardMessage")
    static let discard = String.localized("notesDiscard")
    static let verseIndicatorAccessibilityLabel = String.localized("notesVerseIndicatorAccessibilityLabel")
}
