import YouVersionPlatformCore
import YouVersionPlatformUI

extension BibleReaderViewModel {
    var selectedVerseTitle: String {
        let references = BibleReference.referencesByMerging(references: Array(selectedVerses).sorted())
        return noteReferenceTitle(for: references)
    }

    /// Saved notes in the displayed chapter that touch any selected verse, each listed once.
    var savedNotesOnSelectedVerses: [YouVersionNote] {
        savedNotes(on: selectedVerses)
    }

    /// Whether saved notes can be opened for editing and deleted: the reader can write notes, or can sign in to.
    var hasSavedNoteActions: Bool {
        hasNotesPermission || YouVersionPlatformConfiguration.isSignInEnabled
    }

    private func savedNotes(on verses: Set<BibleReference>) -> [YouVersionNote] {
        guard hasReadNotesPermission else {
            return []
        }
        var seenIDs: Set<String> = []
        return verses.sorted()
            .flatMap { noteIndicators.notes(for: $0) }
            .filter { seenIDs.insert($0.id).inserted }
    }

    /// Formats each attached range independently to preserve gaps in the saved passage.
    func noteReferenceTitle(for references: [BibleReference]) -> String {
        let titles = references.map { version?.displayTitle(for: $0, includesVersionAbbreviation: false) ?? $0.passageId }
        return titles.joined(separator: .localized("shareableVerse.referencesSeparator"))
    }

    /// Shows the saved attachment while editing, or the captured selection when creating.
    func noteEditorReferenceTitle(for draft: BibleReaderNoteDraft) -> String {
        guard let editingNote = draft.editingNote else {
            return draft.referenceTitle
        }
        return noteReferenceTitle(for: editingNote.references ?? [])
    }

    /// Captures the selection and opens Notes only after sign-in and the `write_notes` OAuth scope are satisfied.
    func startNote() {
        notesAuthenticationDidChange()
        let references = BibleReference.referencesByMerging(references: Array(selectedVerses).sorted())
        guard !references.isEmpty else {
            return
        }
        guard (isSignedIn && hasNotesPermission) || YouVersionPlatformConfiguration.isSignInEnabled else {
            return
        }
        let draft: BibleReaderNoteDraft
        if let pendingNoteDraft, pendingNoteDraft.references == references {
            pendingNoteDraft.replaceSavedNotes(with: savedNotesOnSelectedVerses)
            draft = pendingNoteDraft
        } else {
            draft = makeNoteDraft(references: Array(selectedVerses), referenceTitle: selectedVerseTitle, savedNotes: savedNotesOnSelectedVerses)
        }
        showingVerseActionsDrawer = false
        if isSignedIn && hasNotesPermission {
            guard let signedInAccount, draft.bind(to: signedInAccount) else {
                return
            }
            pendingNoteDraft = nil
            isNoteAuthorizationPending = false
            noteDraft = draft
        } else {
            pendingNoteDraft = draft
            isNoteAuthorizationPending = true
            if isSignedIn {
                startSignInFlow = true
            } else {
                showingSignInSheet = true
            }
        }
    }

    /// Opens the tapped verse's saved notes, without a composer.
    func showNotes(for reference: BibleReference, notes: [YouVersionNote]) {
        guard isSignedIn && !notes.isEmpty else {
            return
        }
        let title = version?.displayTitle(for: reference, includesVersionAbbreviation: false) ?? reference.passageId
        showingVerseActionsDrawer = false
        noteDraft = makeNoteDraft(references: [reference], referenceTitle: title, savedNotes: notes, isSavedNotesOnly: true)
    }

    /// Whether the open list emptied and the Reader has moved to another chapter, so its own chapter will not refresh.
    var isNotesSheetStranded: Bool {
        guard let noteDraft else {
            return false
        }
        return noteDraft.isSavedNotesListEmpty && reference.chapterReference != noteDraft.references.first?.chapterReference
    }

    /// Lists the refreshed notes in the open draft, closing an emptied list once a refresh confirms nothing is left.
    /// While notes load, or once another chapter's notes replace them, the draft keeps the notes it lists.
    /// A stranded list closes without waiting for a refresh.
    func syncNoteDraftWithIndicators() {
        guard let noteDraft else {
            return
        }
        let hasRefreshed = !noteIndicators.isLoading && noteIndicators.chapter == noteDraft.references.first?.chapterReference
        noteDraft.syncSavedNotes(
            with: hasRefreshed ? savedNotes(on: noteDraft.selection) : noteDraft.savedNotes,
            hasLoadFailed: hasRefreshed && noteIndicators.hasLoadFailed
        )
        if isNotesSheetStranded || (hasRefreshed && noteDraft.showsSavedNotesProgress) {
            finishNote(noteDraft)
        }
    }

    /// Opens the captured draft when authentication granted the `write_notes` OAuth scope.
    func continuePendingNote(with grantedPermissions: [String]) {
        guard isNoteAuthorizationPending, let pendingNoteDraft else {
            return
        }
        guard isSignedIn && grantedPermissions.contains(Self.notesPermission) else {
            cancelPendingNote()
            return
        }
        guard let signedInAccount, pendingNoteDraft.bind(to: signedInAccount) else {
            invalidateNoteDrafts()
            return
        }
        pendingNoteDraft.replaceSavedNotes(with: savedNotes(on: pendingNoteDraft.selection))
        self.pendingNoteDraft = nil
        isNoteAuthorizationPending = false
        showingVerseActionsDrawer = false
        noteDraft = pendingNoteDraft
    }

    /// Clears drafts on account replacement or loss of access to their saved notes, preserving unbound selections.
    func notesAuthenticationDidChange() {
        if let noteDraft, signedInAccount == nil || noteDraft.account != signedInAccount ||
            ((!noteDraft.savedNotes.isEmpty || noteDraft.view != .composer) && !hasReadNotesPermission) {
            noteDraft.invalidate()
            self.noteDraft = nil
            invalidateNotesSignIn()
            removeVerseSelection()
        }
        if let pendingNoteDraft, pendingNoteDraft.account != nil && pendingNoteDraft.account != signedInAccount {
            pendingNoteDraft.invalidate()
            self.pendingNoteDraft = nil
            isNoteAuthorizationPending = false
            invalidateNotesSignIn()
        }
        if !hasReadNotesPermission {
            pendingNoteDraft?.replaceSavedNotes(with: [])
        }
    }

    /// Invalidates all note state, including operations still awaiting authorization or the server.
    func invalidateNoteDrafts() {
        noteDraft?.invalidate()
        pendingNoteDraft?.invalidate()
        noteDraft = nil
        pendingNoteDraft = nil
        isNoteAuthorizationPending = false
    }

    private func makeNoteDraft(
        references: [BibleReference], referenceTitle: String, savedNotes: [YouVersionNote], isSavedNotesOnly: Bool = false
    ) -> BibleReaderNoteDraft {
        BibleReaderNoteDraft(
            references: references, referenceTitle: referenceTitle, savedNotes: savedNotes, isSavedNotesOnly: isSavedNotesOnly,
            account: signedInAccount, currentAccount: { [weak self] in self?.signedInAccount }
        )
    }

    /// Pauses authorization while retaining the captured draft and selection for an explicit retry.
    func cancelPendingNote() {
        guard isNoteAuthorizationPending, let pendingNoteDraft else {
            return
        }
        isNoteAuthorizationPending = false
        selectedVerses = pendingNoteDraft.selection
        showingVerseActionsDrawer = !selectedVerses.isEmpty
    }

    /// Requests closing the sheet, confirming when any field has changed.
    func requestDismissNote() {
        if noteDraft?.requestDismissal(.close) == true {
            discardNote()
        }
    }

    /// Requests a return from the Edit view to where the note was opened, confirming when any field has changed.
    func requestLeaveNoteEdit() {
        if let noteDraft, noteDraft.view == .edit && noteDraft.requestDismissal(.back) {
            leaveNoteEdit()
        }
    }

    /// Discards unsaved changes and finishes the dismissal the reader confirmed.
    func confirmDiscardNote(_ dismissal: NoteDismissal) {
        switch dismissal {
        case .back: leaveNoteEdit()
        case .close: discardNote()
        }
    }

    private func leaveNoteEdit() {
        noteDraft?.leaveEdit()
        syncNoteDraftWithIndicators()
    }

    /// Discards this draft and clears the verse selection.
    func discardNote() {
        guard noteDraft?.isBusy != true else {
            return
        }
        noteDraft = nil
        removeVerseSelection()
    }

    /// Closes this draft without affecting a later composer.
    func finishNote(_ draft: BibleReaderNoteDraft) {
        guard noteDraft === draft else {
            return
        }
        noteDraft = nil
        removeVerseSelection()
    }
}
