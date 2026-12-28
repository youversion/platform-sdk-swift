import Foundation
import SwiftUI
import Testing
@testable import YouVersionPlatformCore
@testable import YouVersionPlatformReader

@MainActor
struct BibleReaderNotesTests {
    private static let chapter = BibleReference(versionId: 3034, bookId: "JHN", chapter: 1)
    private static let nextChapter = BibleReference(versionId: 3034, bookId: "JHN", chapter: 2)
    private static let verse = BibleReference(versionId: 3034, bookId: "JHN", chapter: 1, verse: 2)
    private let first = BibleReference(versionId: 3034, bookId: "JHN", chapter: 3, verse: 16)
    private let second = BibleReference(versionId: 3034, bookId: "JHN", chapter: 3, verse: 17)

    @Test(arguments: [
        [BibleReference](),
        [BibleReference(versionId: 3034, bookId: "JHN", chapter: 3)],
        [BibleReference(versionId: 3034, bookId: "JHN", chapter: 3, verse: 16), BibleReference(versionId: 111, bookId: "JHN", chapter: 3, verse: 18)],
        [BibleReference(versionId: 3034, bookId: "JHN", chapter: 3, verse: 16), BibleReference(versionId: 3034, bookId: "JHN", chapter: 4, verse: 18)]
    ])
    func invalidReferenceSelectionsCannotSave(references: [BibleReference]) async {
        var didCreate = false
        let draft = BibleReaderNoteDraft(references: references, referenceTitle: "Invalid selection", account: nil, currentAccount: { nil }) { _ in didCreate = true }
        draft.content = "Reflection"
        #expect(!draft.canSave)
        #expect(await draft.save() == false)
        #expect(!didCreate)
    }

    @Test
    func capturesAndMergesSelectionBeforeOpeningComposer() {
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel(
            isSignedIn: true, hasPermission: { $0 == YouVersionAPI.Users.writeNotesPermission }
        )
        viewModel.selectedVerses = [first, second]
        viewModel.showingVerseActionsDrawer = true
        viewModel.startNote()
        let draft = viewModel.noteDraft
        #expect(draft?.referenceTitle.isEmpty == false)
        #expect(!viewModel.showingVerseActionsDrawer)
        #expect(draft?.references == [BibleReference(versionId: 3034, bookId: "JHN", chapter: 3, verseStart: 16, verseEnd: 17)])
        viewModel.selectedVerses = []
        #expect(draft?.references.count == 1)
    }

    @Test
    func savingConsecutiveVersesShowsTheSameNoteOnBothIndicators() async throws {
        var savedNotes: [YouVersionNote] = []
        let model = BibleNoteIndicatorsModel(hasAccess: { true }) { _, _ in
            let encoded = try JSONEncoder().encode(savedNotes)
            let data = Data("{\"data\":".utf8) + encoded + Data("}".utf8)
            return try JSONDecoder().decode(YouVersionNoteCollection.self, from: data)
        }
        let draft = BibleReaderNoteDraft(references: [first, second], referenceTitle: "John 3:16–17", account: nil, currentAccount: { nil }) { request in
            let data = try JSONEncoder().encode(request)
            var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
            json["id"] = "consecutive-note"
            savedNotes = [try JSONDecoder().decode(YouVersionNote.self, from: JSONSerialization.data(withJSONObject: json))]
        }
        await model.load(first.chapterReference)
        #expect(model.notes(for: first).isEmpty)
        #expect(model.notes(for: second).isEmpty)
        draft.content = "Reflection on both verses"
        #expect(await draft.save())
        await model.load(first.chapterReference)
        #expect(model.notes(for: first).map(\.id) == ["consecutive-note"])
        #expect(model.notes(for: second).map(\.id) == ["consecutive-note"])
        let neighbor = BibleReference(versionId: first.versionId, bookId: first.bookId, chapter: first.chapter, verse: 18)
        #expect(model.notes(for: neighbor).isEmpty)
    }

    private func viewModelWithSavedNotes(
        canReadNotes: Bool = true,
        hasPermission: @escaping @MainActor (String) -> Bool = { _ in true }
    ) async throws -> BibleReaderViewModel {
        let page = try JSONDecoder().decode(YouVersionNoteCollection.self, from: Data("""
        {"data":[
         {"id":"spanning","content":"On 1, 2, and 4","status":"private","passage":{"bible_id":3034,"passage_id":"JHN.1.1-2+JHN.1.4"}},
         {"id":"second","content":"On 2","status":"private","passage":{"bible_id":3034,"passage_id":"JHN.1.2"}},
         {"id":"other-version","content":"On 3 elsewhere","status":"private","passage":{"bible_id":111,"passage_id":"JHN.1.3"}}
        ]}
        """.utf8))
        let noteIndicators = BibleNoteIndicatorsModel(hasAccess: { canReadNotes }) { _, _ in page }
        await noteIndicators.load(BibleReference(versionId: 3034, bookId: "JHN", chapter: 1))
        return BibleReaderViewModelTestSupport.makeViewModel(
            isSignedIn: true, hasPermission: hasPermission, noteIndicators: noteIndicators
        )
    }

    @Test(arguments: [
        ([1], 1), ([4], 1), ([2], 2), ([1, 4], 1), ([2, 3], 2), ([3], 0)
    ])
    func savedNoteCountCountsEachNoteOnTheSelectionOnce(verses: [Int], count: Int) async throws {
        let viewModel = try await viewModelWithSavedNotes()
        viewModel.selectedVerses = Set(verses.map { BibleReference(versionId: 3034, bookId: "JHN", chapter: 1, verse: $0) })
        #expect(viewModel.savedNotesOnSelectedVerses.count == count)
    }

    @Test
    func savedNoteCountIsZeroWithoutReadNotesAccess() async throws {
        let viewModel = try await viewModelWithSavedNotes(canReadNotes: false)
        viewModel.selectedVerses = [BibleReference(versionId: 3034, bookId: "JHN", chapter: 1, verse: 2)]
        #expect(viewModel.savedNotesOnSelectedVerses.isEmpty)
    }

    @Test
    func saveOpensComposerWithTheSelectionsSavedNotes() async throws {
        let viewModel = try await viewModelWithSavedNotes()
        viewModel.selectedVerses = Set([2, 3].map { BibleReference(versionId: 3034, bookId: "JHN", chapter: 1, verse: $0) })
        viewModel.startNote()
        let draft = try #require(viewModel.noteDraft)
        #expect(Set(draft.savedNotes.map(\.id)) == ["spanning", "second"])
        #expect(draft.savedNotes.count == 2)
    }

    @Test
    func pendingDraftDropsSavedNotesWhenReadNotesIsRevoked() async throws {
        let permissions = GrantedPermissions(values: [YouVersionAPI.Users.readNotesPermission])
        let viewModel = try await viewModelWithSavedNotes { permissions.values.contains($0) }
        let verse = BibleReference(versionId: 3034, bookId: "JHN", chapter: 1, verse: 2)
        viewModel.selectedVerses = [verse]
        viewModel.startNote()
        #expect(viewModel.pendingNoteDraft?.savedNotes.count == 2)
        permissions.values = [YouVersionAPI.Users.writeNotesPermission]
        viewModel.completeSignInFlow(with: [YouVersionAPI.Users.writeNotesPermission])
        let draft = try #require(viewModel.noteDraft)
        #expect(draft.savedNotes.isEmpty)
        #expect(draft.references == [verse])
    }

    @Test(arguments: [
        ([], ["spanning", "second"]),
        (["spanning", "second"], ["spanning"])
    ], [false, true])
    func pendingSaveListsTheSavedNotesTheBadgeCountsWhenItOpens(notes: ([String], [String]), resumesAfterSignIn: Bool) async throws {
        let (before, after) = notes
        var noteIDs = before
        let noteIndicators = BibleNoteIndicatorsModel(hasAccess: { true }) { _, _ in try Self.notesPage(noteIDs) }
        let chapter = BibleReference(versionId: 3034, bookId: "JHN", chapter: 1)
        await noteIndicators.load(chapter)
        let permissions = GrantedPermissions(values: [YouVersionAPI.Users.readNotesPermission])
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel(
            isSignedIn: true, hasPermission: { permissions.values.contains($0) }, noteIndicators: noteIndicators
        )
        viewModel.selectedVerses = [BibleReference(versionId: 3034, bookId: "JHN", chapter: 1, verse: 2)]
        viewModel.startNote()
        noteIDs = after
        await noteIndicators.load(chapter)
        permissions.values.insert(YouVersionAPI.Users.writeNotesPermission)
        if resumesAfterSignIn {
            viewModel.completeSignInFlow(with: [YouVersionAPI.Users.writeNotesPermission])
        } else {
            viewModel.cancelSignInFlow()
            viewModel.startNote()
        }
        let draft = try #require(viewModel.noteDraft)
        #expect(draft.savedNotes.map(\.id) == after)
    }

    @Test
    func saveStartedSignedOutListsTheSavedNotesLoadedAfterSignIn() async throws {
        var isSignedIn = false
        let noteIndicators = BibleNoteIndicatorsModel(hasAccess: { isSignedIn }) { _, _ in try Self.notesPage(["spanning", "second"]) }
        let chapter = BibleReference(versionId: 3034, bookId: "JHN", chapter: 1)
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel(
            readIsSignedIn: { isSignedIn }, hasPermission: { _ in isSignedIn }, noteIndicators: noteIndicators
        )
        viewModel.selectedVerses = [BibleReference(versionId: 3034, bookId: "JHN", chapter: 1, verse: 2)]
        viewModel.startNote()
        viewModel.cancelSignInPrompt()
        isSignedIn = true
        await noteIndicators.load(chapter)
        viewModel.startNote()
        let draft = try #require(viewModel.noteDraft)
        #expect(draft.savedNotes.map(\.id) == ["spanning", "second"])
    }

    private static func notesPage(_ ids: [String]) throws -> YouVersionNoteCollection {
        let notes = [
            "spanning": #"{"id":"spanning","content":"On 1, 2, and 4","status":"private","passage":{"bible_id":3034,"passage_id":"JHN.1.1-2+JHN.1.4"}}"#,
            "second": #"{"id":"second","content":"On 2","status":"private","passage":{"bible_id":3034,"passage_id":"JHN.1.2"}}"#
        ]
        let json = #"{"data":["# + ids.compactMap { notes[$0] }.joined(separator: ",") + "]}"
        return try JSONDecoder().decode(YouVersionNoteCollection.self, from: Data(json.utf8))
    }

    @Test
    func emptySelectionDoesNotOpenComposer() {
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel(
            isSignedIn: true, hasPermission: { $0 == YouVersionAPI.Users.writeNotesPermission }
        )
        viewModel.startNote()
        #expect(viewModel.noteDraft == nil)
    }

    @Test
    func separatedVersesSaveWithoutIncludingTheGap() async throws {
        let third = BibleReference(versionId: 3034, bookId: "JHN", chapter: 3, verse: 18)
        var created: YouVersionNoteCreateRequest?
        let draft = BibleReaderNoteDraft(references: [first, third], referenceTitle: "John 3:16, 18", account: nil, currentAccount: { nil }) { created = $0 }
        draft.content = "Reflection"
        #expect(draft.references.count == 2)
        #expect(draft.references == [first, third])
        #expect(draft.canSave)
        #expect(await draft.save())
        let references = try #require(created?.references)
        #expect(references == [first, third])
    }

    @Test(arguments: ["", " \n\t "])
    func blankContentCannotSaveTheSelectedVerse(content: String) async {
        var created: YouVersionNoteCreateRequest?
        let draft = BibleReaderNoteDraft(references: [first], referenceTitle: "John 3:16", account: nil, currentAccount: { nil }) { created = $0 }
        draft.content = content
        #expect(!draft.canSave)
        #expect(await draft.save() == false)
        #expect(created == nil)
    }

    @Test
    func newNoteRequiresTextEvenAfterPrivacyAndColorEdits() {
        let draft = BibleReaderNoteDraft(references: [first], referenceTitle: "John 3:16", account: nil, currentAccount: { nil })
        #expect(!draft.canSave)
        draft.isPublic = true
        #expect(!draft.hasTextChanges)
        #expect(!draft.canSave)
        draft.isPublic = false
        #expect(!draft.canSave)
        draft.colorHex = "ffec5b"
        #expect(!draft.canSave)
        draft.colorHex = nil
        #expect(!draft.canSave)
        draft.content = "Reflection"
        draft.isPublic = true
        #expect(draft.canSave)
        draft.isPublic = false
        #expect(draft.canSave)
    }

    @Test
    func savesExactContentVisibilityColorAndCapturedPassage() async throws {
        var captured: YouVersionNoteCreateRequest?
        let draft = BibleReaderNoteDraft(references: [first, second], referenceTitle: "John 3:16-17", account: nil, currentAccount: { nil }) { captured = $0 }
        draft.content = "My reflection\nAnother line"
        draft.isPublic = true
        draft.colorHex = "ffec5b"
        #expect(await draft.save())
        let request = try #require(captured)
        #expect(request.content == draft.content)
        #expect(request.status == .public)
        #expect(request.color == "ffec5b")
        #expect(request.references == [BibleReference(versionId: 3034, bookId: "JHN", chapter: 3, verseStart: 16, verseEnd: 17)])
        #expect(!draft.isSaving)
    }

    @Test
    func failedCreateRetainsDraftAndIdempotencyUntilPayloadChanges() async throws {
        var requests: [YouVersionNoteCreateRequest] = []
        let draft = BibleReaderNoteDraft(references: [first], referenceTitle: "John 3:16", account: nil, currentAccount: { nil }) { request in
            requests.append(request)
            throw URLError(.timedOut)
        }
        draft.content = "Keep this text"
        #expect(await draft.save() == false)
        #expect(draft.showingSaveError)
        #expect(draft.content == "Keep this text")
        #expect(!draft.isSaving)
        #expect(await draft.save() == false)
        #expect(requests[0].requestID == requests[1].requestID)
        #expect(requests[0].status == .private)
        draft.isPublic = true
        #expect(await draft.save() == false)
        #expect(requests[2].requestID != requests[1].requestID)
        #expect(requests[2].status == .public)
    }

    @Test
    func authorizationFailureDoesNotSendCreateOrLoseText() async {
        var didCreate = false
        let draft = BibleReaderNoteDraft(references: [first], referenceTitle: "John 3:16", account: nil, currentAccount: { nil }) { _ in didCreate = true }
        draft.content = "Keep me"
        let saved = await draft.save(authorize: { throw YouVersionAPIError.notPermitted })
        #expect(!saved)
        #expect(!didCreate)
        #expect(draft.content == "Keep me")
        #expect(draft.showingSaveError)
        #expect(!draft.isSaving)
    }

    @Test
    func savingBlocksDuplicateSubmitAndDismissal() async {
        var continuation: CheckedContinuation<Void, Never>?
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel(
            isSignedIn: true, hasPermission: { $0 == YouVersionAPI.Users.writeNotesPermission }
        )
        let draft = BibleReaderNoteDraft(references: [first], referenceTitle: "John 3:16", account: nil, currentAccount: { nil }) { _ in
            await withCheckedContinuation { continuation = $0 }
        }
        draft.content = "Reflection"
        viewModel.noteDraft = draft
        let task = Task { await draft.save() }
        while continuation == nil { await Task.yield() }
        #expect(draft.isSaving)
        #expect(await draft.save() == false)
        viewModel.requestDismissNote()
        viewModel.discardNote()
        #expect(viewModel.noteDraft === draft)
        #expect(!draft.showingDiscardConfirmation)
        continuation?.resume()
        #expect(await task.value)
    }

    @Test
    func dismissalConfirmsAllChangedFieldsAndDiscardClearsSelection() {
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel(
            isSignedIn: true, hasPermission: { $0 == YouVersionAPI.Users.writeNotesPermission }
        )
        viewModel.selectedVerses = [first]
        viewModel.startNote()
        viewModel.noteDraft?.content = "Unsaved"
        viewModel.requestDismissNote()
        #expect(viewModel.noteDraft?.showingDiscardConfirmation == true)
        #expect(viewModel.selectedVerses == [first])
        viewModel.noteDraft?.showingDiscardConfirmation = false
        #expect(viewModel.noteDraft?.content == "Unsaved")
        viewModel.discardNote()
        #expect(viewModel.noteDraft == nil)
        #expect(viewModel.selectedVerses.isEmpty)
        viewModel.selectedVerses = [first]
        viewModel.startNote()
        viewModel.noteDraft?.isPublic = true
        viewModel.requestDismissNote()
        #expect(viewModel.noteDraft?.showingDiscardConfirmation == true)
        viewModel.discardNote()
        viewModel.selectedVerses = [first]
        viewModel.startNote()
        viewModel.noteDraft?.colorHex = "ffec5b"
        viewModel.requestDismissNote()
        #expect(viewModel.noteDraft?.showingDiscardConfirmation == true)
        viewModel.noteDraft?.colorHex = nil
        viewModel.noteDraft?.showingDiscardConfirmation = false
        viewModel.requestDismissNote()
        #expect(viewModel.noteDraft == nil)
    }

    @Test
    func indicatorOpensOnlyTheTappedVersesSavedNotes() throws {
        let note = try JSONDecoder().decode(YouVersionNote.self, from: Data("""
        {"id":"original","content":"Original text","status":"public","color":"ffec5b",
         "passage":{"bible_id":3034,"passage_id":"JHN.3.16-17"}}
        """.utf8))
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel(isSignedIn: true, hasPermission: { _ in false })
        viewModel.showingVerseActionsDrawer = true
        viewModel.showNotes(for: second, notes: [note])
        let draft = try #require(viewModel.noteDraft)
        #expect(!viewModel.showingVerseActionsDrawer)
        #expect(draft.savedNotes == [note])
        #expect(draft.references == [second])
        #expect(draft.isSavedNotesOnly)
        #expect(draft.view == .savedNotes)
        #expect(draft.showsSavedNotes)
        #expect(!draft.canSave)
    }

    @Test
    func editorTitleUsesTheSavedRangeRatherThanTheTappedVerse() throws {
        let note = try JSONDecoder().decode(YouVersionNote.self, from: Data("""
        {"id":"original","content":"Saved note","status":"private",
         "passage":{"bible_id":3034,"passage_id":"JHN.3.16-18"}}
        """.utf8))
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel(isSignedIn: true, hasPermission: { _ in true })
        viewModel.versionsViewModel.switchToVersion(BibleReaderViewModelTestSupport.makeBibleVersion(id: first.versionId))
        viewModel.showNotes(for: first, notes: [note])
        let draft = try #require(viewModel.noteDraft)
        #expect(viewModel.noteEditorReferenceTitle(for: draft) == "John 3:16")

        draft.edit(noteID: note.id)
        #expect(viewModel.noteEditorReferenceTitle(for: draft) == "John 3:16-18")
    }

    @Test
    func savingAnExistingNoteUpdatesItsIDAndSendsOnlyChangedContent() async throws {
        let notes = try JSONDecoder().decode([YouVersionNote].self, from: Data("""
        [{"id":"first","content":"First note","status":"private"},
         {"id":"original","content":"Original text","status":"public","color":"ffec5b","title":"Original title",
          "tags":["reflection"],"passage":{"bible_id":3034,"passage_id":"JHN.3.16-17"}}]
        """.utf8))
        var didCreate = false
        var updates: [(String, Data)] = []
        let draft = BibleReaderNoteDraft(
            references: [first], referenceTitle: "John 3:16", savedNotes: notes, account: nil, currentAccount: { nil },
            createNote: { _ in didCreate = true },
            updateNote: { id, update in updates.append((id, try JSONEncoder().encode(update))) }
        )
        draft.edit(noteID: "original")
        #expect(draft.content == "Original text")
        #expect(draft.isPublic)
        #expect(draft.colorHex == "ffec5b")
        #expect(!draft.canSave)
        #expect(await draft.save() == false)
        #expect(updates.isEmpty)

        draft.content = "Edited text"
        draft.edit(noteID: "original")
        #expect(await draft.save())
        #expect(!didCreate)
        let (id, data) = try #require(updates.first)
        #expect(updates.count == 1)
        #expect(id == "original")
        #expect(try JSONDecoder().decode([String: String].self, from: data) == ["content": "Edited text"])
    }

    @Test(arguments: [true, false])
    func metadataPatchPreservesDraftAfterFailureAndRetriesSameChanges(clearsColor: Bool) async throws {
        let note = try JSONDecoder().decode(YouVersionNote.self, from: Data("""
        {"id":"original","content":"","status":"public","color":"ffec5b"}
        """.utf8))
        var payloads: [Data] = []
        let draft = BibleReaderNoteDraft(
            references: [first], referenceTitle: "John 3:16", savedNotes: [note], account: nil, currentAccount: { nil },
            updateNote: { id, update in
                #expect(id == note.id)
                let encoder = JSONEncoder()
                encoder.outputFormatting = .sortedKeys
                payloads.append(try encoder.encode(update))
                if payloads.count == 1 {
                    throw URLError(.notConnectedToInternet)
                }
            }
        )
        draft.edit(noteID: note.id)
        draft.isPublic = false
        draft.colorHex = clearsColor ? nil : "b4ffc1"
        #expect(await draft.save() == false)
        #expect(draft.showingSaveError)
        #expect(draft.editingNote?.id == note.id)
        #expect(draft.canSave)
        #expect(await draft.save())
        let expectedPayload = clearsColor
            ? #"{"color":null,"status":"private"}"#
            : #"{"color":"b4ffc1","status":"private"}"#
        #expect(payloads == [Data(expectedPayload.utf8), Data(expectedPayload.utf8)])
    }

    @Test
    func reselectingTheSavedColorRestoresItsEncodingWithoutEnablingSave() throws {
        let note = try JSONDecoder().decode(YouVersionNote.self, from: Data("""
        {"id":"original","content":"Saved reflection","status":"private","color":"#80DFDCFF"}
        """.utf8))
        let draft = BibleReaderNoteDraft(
            references: [first], referenceTitle: "John 3:16", savedNotes: [note], account: nil, currentAccount: { nil }
        )
        draft.edit(noteID: note.id)
        draft.colorHex = nil
        #expect(draft.canSave)
        draft.selectColor(hex: "dfdcff")
        #expect(draft.colorHex == note.color)
        #expect(!draft.canSave)
    }

    @Test
    func existingNoteRequiresAnEditAndRevertingItDisablesSave() throws {
        let note = try JSONDecoder().decode(YouVersionNote.self, from: Data("""
        {"id":"original","content":"Saved reflection","status":"private"}
        """.utf8))
        let draft = BibleReaderNoteDraft(references: [first], referenceTitle: "John 3:16", savedNotes: [note], account: nil, currentAccount: { nil })
        draft.edit(noteID: note.id)
        #expect(!draft.canSave)
        #expect(!draft.hasChanges)
        draft.content = ""
        #expect(!draft.canSave)
        draft.content = "  \n"
        #expect(!draft.canSave)
        draft.content = "Edited text"
        #expect(draft.canSave)
        draft.content = note.content
        #expect(!draft.canSave)
        draft.isPublic = true
        #expect(draft.canSave)
        draft.isPublic = false
        #expect(!draft.canSave)
        draft.colorHex = "ffec5b"
        #expect(draft.canSave)
        draft.colorHex = nil
        #expect(!draft.canSave)
        #expect(!draft.hasChanges)
    }

    @Test
    func deletionRemovesOnlyTheConfirmedNoteAndKeepsComposerText() async throws {
        let data = Data("""
        [{"id":"first","content":"Saved text","status":"private"},
         {"id":"second","content":"Another note","status":"public"}]
        """.utf8)
        let notes = try JSONDecoder().decode([YouVersionNote].self, from: data)
        var deletedIDs: [String] = []
        let draft = BibleReaderNoteDraft(
            references: [first], referenceTitle: "John 3:16", savedNotes: notes, account: nil, currentAccount: { nil },
            deleteNote: { deletedIDs.append($0) }
        )
        draft.content = "Unsaved reflection"
        draft.isPublic = true
        #expect(await draft.delete(notes[0]))
        #expect(deletedIDs == ["first"])
        #expect(draft.savedNotes == [notes[1]])
        #expect(draft.content == "Unsaved reflection")
        #expect(draft.isPublic)
        #expect(!draft.isBusy)
        #expect(await draft.delete(notes[0]) == false)
        #expect(deletedIDs == ["first"])
    }

    @Test(arguments: [true, false])
    func failedDeletionRetainsSavedNoteAndDraft(failsAuthorization: Bool) async throws {
        let note = try JSONDecoder().decode(YouVersionNote.self, from: Data("""
        {"id":"original","content":"Saved text","status":"private"}
        """.utf8))
        var didDelete = false
        let draft = BibleReaderNoteDraft(
            references: [first], referenceTitle: "John 3:16", savedNotes: [note], account: nil, currentAccount: { nil },
            deleteNote: { _ in
                didDelete = true
                throw URLError(.notConnectedToInternet)
            }
        )
        draft.content = "Keep this draft"
        let deleted = await draft.delete(note, authorize: {
            if failsAuthorization { throw YouVersionAPIError.notPermitted }
        })
        #expect(!deleted)
        #expect(didDelete == !failsAuthorization)
        #expect(draft.savedNotes == [note])
        #expect(draft.content == "Keep this draft")
        #expect(draft.showingSaveError)
        #expect(!draft.isBusy)
    }

    @Test
    func deletionBlocksConcurrentSaveDeleteAndDismissal() async throws {
        let note = try JSONDecoder().decode(YouVersionNote.self, from: Data("""
        {"id":"original","content":"Saved text","status":"private"}
        """.utf8))
        var continuation: CheckedContinuation<Void, Never>?
        let draft = BibleReaderNoteDraft(
            references: [first], referenceTitle: "John 3:16", savedNotes: [note], account: nil, currentAccount: { nil },
            deleteNote: { _ in await withCheckedContinuation { continuation = $0 } }
        )
        draft.content = "Keep me"
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel(isSignedIn: true)
        viewModel.noteDraft = draft
        let task = Task { await draft.delete(note) }
        while continuation == nil { await Task.yield() }
        #expect(draft.isDeleting)
        #expect(!draft.canSave)
        #expect(await draft.save() == false)
        #expect(await draft.delete(note) == false)
        viewModel.requestDismissNote()
        viewModel.discardNote()
        #expect(viewModel.noteDraft === draft)
        continuation?.resume()
        #expect(await task.value)
    }

    @Test
    func completedSaveCannotCloseANewerDraft() {
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel(
            isSignedIn: true, hasPermission: { $0 == YouVersionAPI.Users.writeNotesPermission }
        )
        let old = BibleReaderNoteDraft(references: [first], referenceTitle: "John 3:16", account: nil, currentAccount: { nil })
        let current = BibleReaderNoteDraft(references: [second], referenceTitle: "John 3:17", account: nil, currentAccount: { nil })
        viewModel.noteDraft = current
        viewModel.finishNote(old)
        #expect(viewModel.noteDraft === current)
        viewModel.finishNote(current)
        #expect(viewModel.noteDraft == nil)
    }

    @Test(arguments: [false, true])
    func openingASavedNoteSwitchesTheSheetToItsOwnEditView(isSavedNotesOnly: Bool) async throws {
        let viewModel = try await viewModelWithOpenNotes(isSavedNotesOnly: isSavedNotesOnly)
        viewModel.versionsViewModel.switchToVersion(BibleReaderViewModelTestSupport.makeBibleVersion(id: 3034))
        let draft = try #require(viewModel.noteDraft)
        let note = try #require(draft.savedNotes.first { $0.id == "spanning" })
        let originKey = draft.viewKey
        #expect(draft.view == (isSavedNotesOnly ? .savedNotes : .composer))
        #expect(draft.showsSavedNotes)
        #expect(draft.isDeletable(note))

        draft.openSavedNote(note)
        let firstEditKey = draft.viewKey
        #expect(viewModel.noteDraft === draft)
        #expect(draft.view == .edit)
        #expect(draft.content == note.content)
        #expect(firstEditKey != originKey)
        #expect(!draft.showsSavedNotes)
        #expect(!draft.isDeletable(note))
        #expect(await draft.delete(note) == false)
        #expect(viewModel.noteEditorReferenceTitle(for: draft) == viewModel.noteReferenceTitle(for: note.references ?? []))
        #expect(viewModel.noteEditorReferenceTitle(for: draft) != draft.referenceTitle)

        viewModel.requestLeaveNoteEdit()
        draft.openSavedNote(note)
        #expect(draft.view == .edit)
        #expect(draft.viewKey != firstEditKey)
    }

    @Test(arguments: [false, true])
    func leavingAnUnchangedEditReturnsToWhereTheNoteWasOpened(isSavedNotesOnly: Bool) async throws {
        let viewModel = try await viewModelWithOpenNotes(isSavedNotesOnly: isSavedNotesOnly)
        let draft = try #require(viewModel.noteDraft)
        let note = try #require(draft.savedNotes.first)
        draft.openSavedNote(note)
        viewModel.requestLeaveNoteEdit()
        #expect(viewModel.noteDraft === draft)
        #expect(draft.view == (isSavedNotesOnly ? .savedNotes : .composer))
        #expect(draft.pendingConfirmation == nil)
        #expect(draft.content.isEmpty)
        #expect(!draft.isPublic)
        #expect(draft.colorHex == nil)
        #expect(!draft.hasChanges)
        #expect(draft.savedNotes.count == 2)
    }

    @Test(arguments: [false, true])
    func leavingAChangedEditAsksBeforeReturningToWhereTheNoteWasOpened(isSavedNotesOnly: Bool) async throws {
        let viewModel = try await viewModelWithOpenNotes(isSavedNotesOnly: isSavedNotesOnly)
        let draft = try #require(viewModel.noteDraft)
        let note = try #require(draft.savedNotes.first)
        draft.openSavedNote(note)
        draft.content = "Edited"
        viewModel.requestLeaveNoteEdit()
        #expect(draft.pendingConfirmation == .discard(.back))
        #expect(draft.view == .edit)

        draft.showingDiscardConfirmation = false
        #expect(draft.pendingConfirmation == nil)
        #expect(draft.view == .edit)
        #expect(draft.content == "Edited")

        viewModel.requestLeaveNoteEdit()
        let dismissal = try #require(draft.pendingDiscardDismissal)
        viewModel.confirmDiscardNote(dismissal)
        #expect(viewModel.noteDraft === draft)
        #expect(draft.view == (isSavedNotesOnly ? .savedNotes : .composer))
        #expect(draft.content.isEmpty)
        #expect(draft.pendingConfirmation == nil)
    }

    @Test(arguments: [false, true])
    func closingAChangedEditAsksBeforeClosingTheWholeSheet(isSavedNotesOnly: Bool) async throws {
        let viewModel = try await viewModelWithOpenNotes(isSavedNotesOnly: isSavedNotesOnly)
        let draft = try #require(viewModel.noteDraft)
        viewModel.selectedVerses = draft.selection
        draft.openSavedNote(try #require(draft.savedNotes.first))
        draft.content = "Edited"
        viewModel.requestDismissNote()
        #expect(draft.pendingConfirmation == .discard(.close))
        #expect(viewModel.noteDraft === draft)

        viewModel.confirmDiscardNote(try #require(draft.pendingDiscardDismissal))
        #expect(viewModel.noteDraft == nil)
        #expect(viewModel.selectedVerses.isEmpty)
    }

    @Test
    func revertingAnEditWithdrawsTheDiscardQuestion() async throws {
        let viewModel = try await viewModelWithOpenNotes(isSavedNotesOnly: true)
        let draft = try #require(viewModel.noteDraft)
        let note = try #require(draft.savedNotes.first)
        draft.openSavedNote(note)
        draft.content = "Edited"
        viewModel.requestLeaveNoteEdit()
        draft.content = note.content
        #expect(!draft.showingDiscardConfirmation)
    }

    @Test(arguments: [false, true])
    func openingASavedNoteOverComposerChangesAsksToReplaceThem(changesColor: Bool) async throws {
        let viewModel = try await viewModelWithOpenNotes(isSavedNotesOnly: false)
        let draft = try #require(viewModel.noteDraft)
        let note = try #require(draft.savedNotes.first)
        if changesColor {
            draft.colorHex = "ffec5b"
        } else {
            draft.isPublic = true
        }
        draft.openSavedNote(note)
        #expect(draft.pendingConfirmation == .replace(noteID: note.id))
        #expect(draft.showingReplaceConfirmation)
        #expect(draft.view == .composer)

        draft.cancelReplace()
        #expect(draft.pendingConfirmation == nil)
        #expect(draft.view == .composer)
        #expect(draft.hasChanges)

        draft.openSavedNote(note)
        draft.confirmReplace(noteID: try #require(draft.pendingReplacementNoteID))
        #expect(draft.pendingConfirmation == nil)
        #expect(draft.view == .edit)
        #expect(draft.editingNote == note)
        #expect(!draft.hasChanges)
    }

    @Test
    func replaceQuestionGoesAwayWithItsNote() async throws {
        let viewModel = try await viewModelWithOpenNotes(isSavedNotesOnly: false)
        let draft = try #require(viewModel.noteDraft)
        let note = try #require(draft.savedNotes.first)
        draft.isPublic = true
        draft.openSavedNote(note)
        draft.syncSavedNotes(with: draft.savedNotes.filter { $0.id != note.id }, hasLoadFailed: false)
        #expect(draft.pendingConfirmation == nil)
        draft.confirmReplace(noteID: note.id)
        #expect(draft.view == .composer)
        #expect(draft.isPublic)
    }

    @Test
    func typingInTheComposerHidesItsSavedNotes() async throws {
        let viewModel = try await viewModelWithOpenNotes(isSavedNotesOnly: false)
        let draft = try #require(viewModel.noteDraft)
        draft.content = "Reflection"
        #expect(!draft.showsSavedNotes)
        draft.content = ""
        #expect(draft.showsSavedNotes)
    }

    @Test(arguments: [false, true])
    func deletingTheLastSavedNoteWaitsForARefreshBeforeClosing(refreshFails: Bool) async throws {
        let server = NotesServer(page: try Self.notesPage(["second"]))
        let (viewModel, draft) = try await viewModelWithLastSavedNote(on: server)
        #expect(await draft.delete(draft.savedNotes[0]))
        #expect(viewModel.noteDraft === draft)
        #expect(draft.showsSavedNotesProgress)

        server.holdsRequests = true
        let refresh = Task { await viewModel.noteIndicators.load(Self.chapter) }
        while server.continuation == nil { await Task.yield() }
        #expect(viewModel.noteIndicators.isLoading)
        viewModel.syncNoteDraftWithIndicators()
        #expect(viewModel.noteDraft === draft)
        #expect(draft.savedNotes.isEmpty)
        #expect(draft.showsSavedNotesProgress)

        if refreshFails {
            server.continuation?.resume(throwing: URLError(.notConnectedToInternet))
        } else {
            server.continuation?.resume(returning: try Self.notesPage([]))
        }
        await refresh.value
        viewModel.syncNoteDraftWithIndicators()
        #expect(!viewModel.noteIndicators.isLoading)
        #expect((viewModel.noteDraft === draft) == refreshFails)
        #expect(draft.showsSavedNotesError == refreshFails)
        #expect(!refreshFails || !draft.showsSavedNotesProgress)
    }

    @Test
    func aRefusedRefreshKeepsTheEmptiedListOpenAndALaterOneRecovers() async throws {
        let server = NotesServer(page: try Self.notesPage(["second"]))
        let (viewModel, draft) = try await viewModelWithLastSavedNote(on: server)
        #expect(await draft.delete(draft.savedNotes[0]))
        server.error = YouVersionAPIError.notPermitted
        await viewModel.noteIndicators.load(Self.chapter)
        viewModel.syncNoteDraftWithIndicators()
        #expect(viewModel.noteDraft === draft)
        #expect(draft.showsSavedNotesError)

        server.error = nil
        server.page = try Self.notesPage(["spanning", "second"])
        await viewModel.noteIndicators.load(Self.chapter)
        viewModel.syncNoteDraftWithIndicators()
        #expect(draft.savedNotes.map(\.id) == ["spanning"])
        #expect(!draft.showsSavedNotesError)
    }

    @Test
    func anotherChaptersNotesLeaveTheOpenListAlone() async throws {
        let viewModel = try await viewModelWithOpenNotes(isSavedNotesOnly: true)
        let draft = try #require(viewModel.noteDraft)
        viewModel.reference = Self.nextChapter
        await viewModel.noteIndicators.load(Self.nextChapter)
        viewModel.syncNoteDraftWithIndicators()
        #expect(viewModel.noteDraft === draft)
        #expect(draft.savedNotes.count == 2)
    }

    @Test(arguments: [false, true])
    func anEmptiedListClosesOnceTheReaderShowsAnotherChapter(advancesBeforeDeletion: Bool) async throws {
        let server = NotesServer(page: try Self.notesPage(["second"]))
        let (viewModel, draft) = try await viewModelWithLastSavedNote(on: server)
        if advancesBeforeDeletion {
            viewModel.reference = Self.nextChapter
            viewModel.syncNoteDraftWithIndicators()
            #expect(!viewModel.isNotesSheetStranded)
            #expect(viewModel.noteDraft === draft)
            #expect(await draft.delete(draft.savedNotes[0]))
        } else {
            #expect(await draft.delete(draft.savedNotes[0]))
            #expect(!viewModel.isNotesSheetStranded)
            #expect(viewModel.noteDraft === draft)
            #expect(draft.showsSavedNotesProgress)
            viewModel.reference = Self.nextChapter
        }
        #expect(viewModel.isNotesSheetStranded)
        viewModel.syncNoteDraftWithIndicators()
        #expect(viewModel.noteDraft == nil)
        #expect(!viewModel.isNotesSheetStranded)
    }

    @Test(arguments: [false, true])
    func anotherChaptersRefreshClosesAListItInterrupted(otherChapterFails: Bool) async throws {
        let server = NotesServer(page: try Self.notesPage(["second"]))
        let (viewModel, draft) = try await viewModelWithLastSavedNote(on: server)
        #expect(await draft.delete(draft.savedNotes[0]))
        server.holdsRequests = true
        let interruptedRefresh = Task { await viewModel.noteIndicators.load(Self.chapter) }
        while server.continuation == nil { await Task.yield() }
        viewModel.syncNoteDraftWithIndicators()
        #expect(viewModel.noteDraft === draft)

        viewModel.reference = Self.nextChapter
        server.holdsRequests = false
        server.error = otherChapterFails ? URLError(.notConnectedToInternet) : nil
        await viewModel.noteIndicators.load(Self.nextChapter)
        #expect(viewModel.noteIndicators.hasLoadFailed == otherChapterFails)
        viewModel.syncNoteDraftWithIndicators()
        #expect(viewModel.noteDraft == nil)
        server.continuation?.resume(returning: try Self.notesPage([]))
        await interruptedRefresh.value
    }

    @Test
    func aListThatCouldNotRefreshClosesOnceTheReaderShowsAnotherChapter() async throws {
        let server = NotesServer(page: try Self.notesPage(["second"]))
        let (viewModel, draft) = try await viewModelWithLastSavedNote(on: server)
        #expect(await draft.delete(draft.savedNotes[0]))
        server.error = URLError(.notConnectedToInternet)
        await viewModel.noteIndicators.load(Self.chapter)
        viewModel.syncNoteDraftWithIndicators()
        #expect(draft.showsSavedNotesError)
        #expect(!viewModel.isNotesSheetStranded)

        viewModel.reference = Self.nextChapter
        #expect(viewModel.isNotesSheetStranded)
        viewModel.syncNoteDraftWithIndicators()
        #expect(viewModel.noteDraft == nil)
    }

    @Test
    func aComposerStaysOpenWhenTheReaderShowsAnotherChapter() async throws {
        let viewModel = try await viewModelWithOpenNotes(isSavedNotesOnly: false)
        let draft = try #require(viewModel.noteDraft)
        draft.syncSavedNotes(with: [], hasLoadFailed: false)
        viewModel.reference = Self.nextChapter
        #expect(!viewModel.isNotesSheetStranded)
        viewModel.syncNoteDraftWithIndicators()
        #expect(viewModel.noteDraft === draft)
    }

    @Test
    func leavingAnEditRemembersItsNoteUntilTheDraftIsInvalidated() async throws {
        let viewModel = try await viewModelWithOpenNotes(isSavedNotesOnly: true)
        let draft = try #require(viewModel.noteDraft)
        let note = try #require(draft.savedNotes.last)
        draft.openSavedNote(note)
        #expect(draft.lastEditedNoteID == nil)
        viewModel.requestLeaveNoteEdit()
        #expect(draft.lastEditedNoteID == note.id)
        draft.invalidate()
        #expect(draft.lastEditedNoteID == nil)
    }

    @Test
    func leavingAnEditClosesAListThatEmptiedMeanwhile() async throws {
        let server = NotesServer(page: try Self.notesPage(["second"]))
        let (viewModel, draft) = try await viewModelWithLastSavedNote(on: server)
        draft.openSavedNote(draft.savedNotes[0])
        server.page = try Self.notesPage([])
        await viewModel.noteIndicators.load(Self.chapter)
        viewModel.syncNoteDraftWithIndicators()
        #expect(viewModel.noteDraft === draft)
        #expect(draft.view == .edit)
        viewModel.requestLeaveNoteEdit()
        #expect(viewModel.noteDraft == nil)
    }

    @Test(arguments: [false, true], [false, true])
    func savedNoteActionsNeedWriteAccessOrSignIn(hasWritePermission: Bool, isSignInEnabled: Bool) {
        let wasEnabled = YouVersionPlatformConfiguration.isSignInEnabled
        func configure(isSignInEnabled: Bool) {
            YouVersionPlatformConfiguration.configure(
                appKey: YouVersionPlatformConfiguration.appKey, apiHost: YouVersionPlatformConfiguration.apiHost,
                appName: YouVersionPlatformConfiguration.appName, isSignInEnabled: isSignInEnabled,
                signInPromptMessage: YouVersionPlatformConfiguration.signInPromptMessage,
                permittedLanguageTags: YouVersionPlatformConfiguration.permittedLanguageTags,
                permittedVersionIds: YouVersionPlatformConfiguration.permittedVersionIds,
                excludedVersionIds: YouVersionPlatformConfiguration.excludedVersionIds
            )
        }
        configure(isSignInEnabled: isSignInEnabled)
        defer { configure(isSignInEnabled: wasEnabled) }
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel(isSignedIn: true, hasPermission: { _ in hasWritePermission })
        #expect(viewModel.hasSavedNoteActions == (hasWritePermission || isSignInEnabled))
    }

    /// Opens the sheet on a verse with two saved notes, from its note marker or from the Save action.
    private func viewModelWithOpenNotes(isSavedNotesOnly: Bool) async throws -> BibleReaderViewModel {
        let viewModel = try await viewModelWithSavedNotes()
        if isSavedNotesOnly {
            viewModel.showNotes(for: Self.verse, notes: viewModel.noteIndicators.notes(for: Self.verse))
        } else {
            viewModel.selectedVerses = [Self.verse]
            viewModel.startNote()
        }
        return viewModel
    }

    /// Opens the list of saved notes the server returns, with deletions that always succeed.
    private func viewModelWithLastSavedNote(on server: NotesServer) async throws -> (BibleReaderViewModel, BibleReaderNoteDraft) {
        let noteIndicators = BibleNoteIndicatorsModel(hasAccess: { true }) { _, _ in try await server.response() }
        await noteIndicators.load(Self.chapter)
        let viewModel = BibleReaderViewModelTestSupport.makeViewModel(
            isSignedIn: true, hasPermission: { _ in true }, noteIndicators: noteIndicators
        )
        let draft = BibleReaderNoteDraft(
            references: [Self.verse], referenceTitle: "John 1:2", savedNotes: noteIndicators.notes(for: Self.verse),
            isSavedNotesOnly: true, account: nil, currentAccount: { nil }, deleteNote: { _ in }
        )
        viewModel.noteDraft = draft
        return (viewModel, draft)
    }

    @Test
    func disabledSignInHidesOnlyAccountActions() {
        let custom = BibleReaderVerseAction(id: "custom", title: "Custom", image: Image(systemName: "star")) { _ in }
        let actions: [BibleReaderVerseAction] = [.share, .highlight, custom, .save, .copy]
#if os(tvOS)
        #expect(actions.visibleActions(isSignInEnabled: false).map(\.id) == ["custom"])
        #expect(actions.visibleActions(isSignInEnabled: true).map(\.id) == ["highlight", "custom", "save"])
#else
        #expect(actions.visibleActions(isSignInEnabled: false).map(\.id) == ["share", "custom", "copy"])
        #expect(actions.visibleActions(isSignInEnabled: true).map(\.id) == actions.map(\.id))
#endif
        #expect([BibleReaderVerseAction.highlight, .save].visibleActions(isSignInEnabled: false).isEmpty)
    }

    @Test
    func customActionReceivesSelection() {
        var selected: [BibleReference] = []
        let action = BibleReaderVerseAction(id: "custom", title: "Custom", image: Image(systemName: "star")) { selected = $0 }
        action.action?([first])
        #expect(action.image == Image(systemName: "star"))
        #expect(selected == [first])
    }

    @Test
    func defaultVerseActionsHaveStableIDsInDisplayOrder() {
        #expect(BibleReaderVerseAction.defaults.map(\.id) == ["highlight", "save", "copy", "share"])
    }

    @Test
    func customActionRetainsProvidedImageAndCallback() {
        let image = Image("custom-action")
        var selected: [BibleReference] = []
        let action = BibleReaderVerseAction(id: "custom-image", title: "Custom", image: image) { selected = $0 }
        #expect(action.image == image)
        action.action?([first, second])
        #expect(selected == [first, second])
    }

}

@MainActor
private final class GrantedPermissions {
    var values: Set<String>

    init(values: Set<String>) {
        self.values = values
    }
}

@MainActor
private final class NotesServer {
    var page: YouVersionNoteCollection
    var error: (any Error)?
    var holdsRequests = false
    private(set) var continuation: CheckedContinuation<YouVersionNoteCollection, any Error>?

    init(page: YouVersionNoteCollection) {
        self.page = page
    }

    func response() async throws -> YouVersionNoteCollection {
        if holdsRequests {
            return try await withCheckedThrowingContinuation { continuation = $0 }
        }
        if let error {
            throw error
        }
        return page
    }
}
