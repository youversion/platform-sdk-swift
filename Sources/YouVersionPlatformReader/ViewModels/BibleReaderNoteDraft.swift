import Foundation
import Observation
import SwiftUI
import YouVersionPlatformCore
import YouVersionPlatformUI

/// What the notes sheet shows for a draft.
enum NoteSheetView: Equatable {
    /// A new note's fields, with the passage's saved notes below until the reader types.
    case composer
    /// Only the passage's saved notes, as a tapped note marker opens them.
    case savedNotes
    /// A saved note's fields.
    case edit
}

/// Tells one opening of a view apart from an earlier opening of the same kind.
struct NoteViewKey: Hashable {
    let view: NoteSheetView
    let editingCount: Int
}

/// A way out of the notes sheet's current view.
enum NoteDismissal: Equatable {
    /// Back from editing a saved note to where it was opened.
    case back
    /// Close the sheet.
    case close
}

/// What the reader is asked before unsaved changes are lost.
enum NotePendingConfirmation: Equatable {
    case discard(NoteDismissal)
    case replace(noteID: String)
}

/// A new or existing note being edited in the reader.
@MainActor
@Observable
final class BibleReaderNoteDraft: Identifiable {
    let id = UUID()
    let references: [BibleReference]
    let selection: Set<BibleReference>
    let referenceTitle: String
    /// Whether the sheet opened as the list of saved notes, without a composer.
    let isSavedNotesOnly: Bool
    private(set) var savedNotes: [YouVersionNote]
    private(set) var account: BibleReaderAccount?
    private(set) var isInvalidated = false
    private let hasValidReferences: Bool
    var content = "" {
        didSet { if content != oldValue { fieldDidChange() } }
    }
    var isPublic = false {
        didSet { if isPublic != oldValue { fieldDidChange() } }
    }
    var colorHex: String? {
        didSet { if colorHex != oldValue { fieldDidChange() } }
    }
    private(set) var isSaving = false
    private(set) var isDeleting = false
    var showingSaveError = false
    private(set) var pendingConfirmation: NotePendingConfirmation?
    private(set) var editingNote: YouVersionNote?
    /// The note the Edit view was last left from, until the list that replaces it has scrolled to that note.
    var lastEditedNoteID: String?
    private var editingCount = 0
    /// Notes this draft deleted, which a refresh that started earlier may still return.
    private var forgottenNoteIDs: Set<String> = []
    private var hasSavedNotesLoadFailed = false
    private var requestID = UUID()
    private var operationTask: Task<Bool, Never>?
    private let currentAccount: @MainActor () -> BibleReaderAccount?
    private let deleteNote: @MainActor (String) async throws -> Void
    private let createNote: @MainActor (YouVersionNoteCreateRequest) async throws -> Void
    private let updateNote: @MainActor (String, YouVersionNoteUpdate) async throws -> Void

    /// Captures the exact selection, including nonconsecutive verses within one chapter.
    init(
        references: [BibleReference],
        referenceTitle: String,
        savedNotes: [YouVersionNote] = [],
        isSavedNotesOnly: Bool = false,
        account: BibleReaderAccount? = BibleReaderAccount.current,
        currentAccount: @escaping @MainActor () -> BibleReaderAccount? = { BibleReaderAccount.current },
        createNote: @escaping @MainActor (YouVersionNoteCreateRequest) async throws -> Void = BibleReaderNoteDraft.defaultCreateNote,
        deleteNote: @escaping @MainActor (String) async throws -> Void = BibleReaderNoteDraft.defaultDeleteNote,
        updateNote: @escaping @MainActor (String, YouVersionNoteUpdate) async throws -> Void = BibleReaderNoteDraft.defaultUpdateNote
    ) {
        selection = Set(references)
        self.references = BibleReference.referencesByMerging(references: references.sorted())
        self.referenceTitle = referenceTitle
        self.savedNotes = savedNotes
        self.isSavedNotesOnly = isSavedNotesOnly
        self.account = account
        self.currentAccount = currentAccount
        hasValidReferences = normalizedNoteReferences(self.references) != nil
        self.createNote = createNote
        self.deleteNote = deleteNote
        self.updateNote = updateNote
    }

    var isBusy: Bool { isSaving || isDeleting }
    var hasTextChanges: Bool { content != (editingNote?.content ?? "") }
    private var hasVisibilityChanges: Bool { isPublic != (editingNote?.status == .public) }
    private var hasColorChanges: Bool { colorHex != editingNote?.color }
    var hasChanges: Bool { hasTextChanges || hasVisibilityChanges || hasColorChanges }
    var view: NoteSheetView {
        if editingNote != nil {
            return .edit
        }
        return isSavedNotesOnly ? .savedNotes : .composer
    }
    var viewKey: NoteViewKey { NoteViewKey(view: view, editingCount: editingCount) }
    /// Whether the view lists saved notes, even once none are left.
    var showsSavedNotes: Bool {
        switch view {
        case .composer: content.isEmpty
        case .savedNotes: true
        case .edit: false
        }
    }
    var isSavedNotesListEmpty: Bool { view == .savedNotes && savedNotes.isEmpty }
    var showsSavedNotesProgress: Bool { isSavedNotesListEmpty && !hasSavedNotesLoadFailed }
    var showsSavedNotesError: Bool { isSavedNotesListEmpty && hasSavedNotesLoadFailed }
    var pendingDiscardDismissal: NoteDismissal? {
        guard case .discard(let dismissal) = pendingConfirmation else {
            return nil
        }
        return dismissal
    }
    var pendingReplacementNoteID: String? {
        guard case .replace(let noteID) = pendingConfirmation else {
            return nil
        }
        return noteID
    }
    var showingDiscardConfirmation: Bool {
        get { pendingDiscardDismissal != nil }
        set {
            if !newValue && showingDiscardConfirmation {
                pendingConfirmation = nil
            }
        }
    }
    var showingReplaceConfirmation: Bool {
        get { pendingReplacementNoteID != nil }
        set {
            if !newValue {
                cancelReplace()
            }
        }
    }
    var canSave: Bool {
        guard view != .savedNotes && !isBusy && !isInvalidated && account == currentAccount() else {
            return false
        }
        if editingNote != nil && !hasTextChanges {
            return hasVisibilityChanges || hasColorChanges
        }
        guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        return editingNote != nil || hasValidReferences
    }

    /// Binds a signed-out selection to the account that completed its authorization.
    func bind(to account: BibleReaderAccount) -> Bool {
        guard !isInvalidated && (self.account == nil || self.account == account) else {
            invalidate()
            return false
        }
        self.account = account
        return true
    }

    /// Replaces the previously saved notes while keeping the selection, for when they changed before the composer opened.
    func replaceSavedNotes(with notes: [YouVersionNote]) {
        savedNotes = notes
    }

    /// Lists refreshed notes, leaving out the ones this draft deleted, and records whether an emptied list could not refresh.
    func syncSavedNotes(with notes: [YouVersionNote], hasLoadFailed: Bool) {
        savedNotes = notes.filter { !forgottenNoteIDs.contains($0.id) }
        hasSavedNotesLoadFailed = hasLoadFailed && savedNotes.isEmpty
        clearInapplicableConfirmation()
    }

    /// Clears account-owned content and cancels any pending authorization or mutation.
    func invalidate() {
        isInvalidated = true
        operationTask?.cancel()
        savedNotes = []
        content = ""
        isPublic = false
        colorHex = nil
        editingNote = nil
        lastEditedNoteID = nil
        showingSaveError = false
        pendingConfirmation = nil
    }

    /// Whether a note can be deleted: it is still listed, and no note is being edited.
    func isDeletable(_ note: YouVersionNote) -> Bool {
        view != .edit && savedNotes.contains { $0.id == note.id }
    }

    /// Opens a listed note for editing, asking first when unsaved changes would be lost.
    func openSavedNote(_ note: YouVersionNote) {
        guard view != .edit && !isBusy && validateAccount() && savedNotes.contains(where: { $0.id == note.id }) else {
            return
        }
        if hasChanges {
            pendingConfirmation = .replace(noteID: note.id)
        } else {
            edit(noteID: note.id)
        }
    }

    /// Replaces unsaved changes with the note the reader was asked about, if it is still listed.
    func confirmReplace(noteID: String) {
        cancelReplace()
        edit(noteID: noteID)
    }

    /// Keeps unsaved changes instead of opening the tapped note.
    func cancelReplace() {
        if showingReplaceConfirmation {
            pendingConfirmation = nil
        }
    }

    /// Drops the edit and returns to the composer or list the note was opened from.
    func leaveEdit() {
        guard view == .edit && !isBusy else {
            return
        }
        lastEditedNoteID = editingNote?.id
        editingNote = nil
        content = ""
        isPublic = false
        colorHex = nil
        requestID = UUID()
        pendingConfirmation = nil
    }

    /// Returns whether the reader may leave now. With unsaved changes it asks to discard them instead.
    func requestDismissal(_ dismissal: NoteDismissal) -> Bool {
        guard !isBusy else {
            return false
        }
        pendingConfirmation = hasChanges ? .discard(dismissal) : nil
        return !hasChanges
    }

    /// Opens a saved note in the Edit view without changing its attachment or other metadata.
    func edit(noteID: String) {
        guard !isBusy && validateAccount() && editingNote?.id != noteID,
              let note = savedNotes.first(where: { $0.id == noteID }) else {
            return
        }
        editingNote = note
        editingCount += 1
        content = note.content
        isPublic = note.status == .public
        colorHex = note.color
        pendingConfirmation = nil
    }

    private func fieldDidChange() {
        requestID = UUID()
        clearInapplicableConfirmation()
    }

    private func clearInapplicableConfirmation() {
        let isReplacementListed = pendingReplacementNoteID.map { noteID in savedNotes.contains { $0.id == noteID } } ?? true
        if !hasChanges || !isReplacementListed {
            pendingConfirmation = nil
        }
    }

    /// Reselecting the saved swatch restores its original encoding and opacity.
    func selectColor(hex: String) {
        if let savedHex = editingNote?.color, let rgb = Color.rgbValue(fromHex: hex), rgb == Color.rgbValue(fromHex: savedHex) {
            colorHex = savedHex
        } else {
            colorHex = hex
        }
    }

    private static func defaultCreateNote(_ request: YouVersionNoteCreateRequest) async throws {
        guard let accessToken = YouVersionPlatformConfiguration.accessToken else {
            throw YouVersionAPIError.missingAuthentication
        }
        _ = try await YouVersionAPI.Notes.createNote(request, accessToken: accessToken)
    }

    private static func defaultUpdateNote(_ id: String, _ update: YouVersionNoteUpdate) async throws {
        guard let accessToken = YouVersionPlatformConfiguration.accessToken else {
            throw YouVersionAPIError.missingAuthentication
        }
        _ = try await YouVersionAPI.Notes.updateNote(id: id, update: update, accessToken: accessToken)
    }

    private static func defaultDeleteNote(_ id: String) async throws {
        guard let accessToken = YouVersionPlatformConfiguration.accessToken else {
            throw YouVersionAPIError.missingAuthentication
        }
        try await YouVersionAPI.Notes.deleteNote(id: id, accessToken: accessToken)
    }

    /// Removes a saved note only after the server confirms deletion, preserving the composer on failure.
    func delete(_ note: YouVersionNote, authorize: @escaping @MainActor () async throws -> Void = {}) async -> Bool {
        guard !isBusy && validateAccount() && isDeletable(note) else {
            return false
        }
        pendingConfirmation = nil
        isDeleting = true
        defer { isDeleting = false }
        let isDeleted = await perform(authorize: authorize) { try await self.deleteNote(note.id) }
        guard isDeleted && validateAccount() else {
            return false
        }
        forgottenNoteIDs.insert(note.id)
        savedNotes.removeAll { $0.id == note.id }
        NotificationCenter.default.post(name: .youVersionNotesChanged, object: nil)
        return true
    }

    /// Creates a new note or patches an existing one. A failure preserves the draft for retry.
    func save(authorize: @escaping @MainActor () async throws -> Void = {}) async -> Bool {
        guard validateAccount() && canSave else {
            return false
        }
        pendingConfirmation = nil
        isSaving = true
        defer { isSaving = false }
        let status: YouVersionNote.Status = isPublic ? .public : .private
        let isSaved: Bool
        if let editingNote {
            let update = YouVersionNoteUpdate(
                content: hasTextChanges ? content : nil,
                color: hasColorChanges ? (colorHex.map { .value($0) } ?? .clear) : nil,
                status: hasVisibilityChanges ? status : nil
            )
            isSaved = await perform(authorize: authorize) { try await self.updateNote(editingNote.id, update) }
        } else {
            let request = YouVersionNoteCreateRequest(
                content: content, status: status, requestID: requestID, color: colorHex, references: references
            )
            isSaved = await perform(authorize: authorize) { try await self.createNote(request) }
        }
        guard isSaved && validateAccount() else {
            return false
        }
        NotificationCenter.default.post(name: .youVersionNotesChanged, object: nil)
        return true
    }

    // Validation also invalidates and cancels account-owned state on failure.
    // swiftlint:disable:next var_over_func
    private func validateAccount() -> Bool {
        guard !isInvalidated && account == currentAccount() else {
            invalidate()
            return false
        }
        return true
    }

    private func perform(
        authorize: @escaping @MainActor () async throws -> Void,
        operation: @escaping @MainActor () async throws -> Void
    ) async -> Bool {
        let task = Task {
            do {
                try Task.checkCancellation()
                try await authorize()
                try Task.checkCancellation()
                guard validateAccount() else {
                    return false
                }
                try await operation()
                try Task.checkCancellation()
                return validateAccount()
            } catch {
                if validateAccount() && !Task.isCancelled {
                    showingSaveError = true
                }
                return false
            }
        }
        operationTask = task
        defer { operationTask = nil }
        return await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
    }
}
