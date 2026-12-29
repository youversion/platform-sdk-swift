#if canImport(UIKit) && !os(tvOS)
import SwiftUI
import Testing
import UIKit
@testable import YouVersionPlatformCore
@testable import YouVersionPlatformReader

@MainActor
struct BibleReaderNotesDrawerTests {
    private static let verse = BibleReference(versionId: 3034, bookId: "JHN", chapter: 1, verse: 2)
    private static let nextChapter = BibleReference(versionId: 3034, bookId: "JHN", chapter: 2)
    private let viewModel = BibleReaderViewModelTestSupport.makeViewModel(isSignedIn: true, hasPermission: { _ in true })

    @Test(arguments: [false, true])
    func deletingTheLastNoteClosesTheSheetOnceTheReaderShowsAnotherChapter(advancesBeforeDeletion: Bool) async throws {
        let draft = try openDraft(noteCount: 1)
        let window = shownWindow(for: draft)
        try await settle(window)
        if advancesBeforeDeletion {
            viewModel.reference = Self.nextChapter
            try await settle(window)
            #expect(viewModel.noteDraft === draft)
            #expect(await draft.delete(draft.savedNotes[0]))
        } else {
            #expect(await draft.delete(draft.savedNotes[0]))
            try await settle(window)
            #expect(viewModel.noteDraft === draft)
            #expect(draft.showsSavedNotesProgress)
            viewModel.reference = Self.nextChapter
        }
        try await settle(window)
        #expect(viewModel.noteDraft == nil)
    }

    @Test(arguments: [false, true])
    func leavingAnEditScrollsBackToItsCard(isSavedNotesOnly: Bool) async throws {
        let draft = try openDraft(noteCount: 40, isSavedNotesOnly: isSavedNotesOnly)
        let window = shownWindow(for: draft)
        try await settle(window)
        #expect(try !isCardVisible(countFromEnd: 10, in: window))

        draft.openSavedNote(draft.savedNotes[30])
        try await settle(window)
        viewModel.requestLeaveNoteEdit()
        try await settle(window)
        #expect(try isCardVisible(countFromEnd: 10, in: window))
        #expect(draft.lastEditedNoteID == nil)
    }

    private func openDraft(noteCount: Int, isSavedNotesOnly: Bool = true) throws -> BibleReaderNoteDraft {
        let notes = (0..<noteCount).map { index in
            let content = Array(repeating: "Note \(index)", count: 9).joined(separator: "\\n")
            return #"{"id":"\#(index)","content":"\#(content)","status":"private","passage":{"bible_id":3034,"passage_id":"JHN.1.2"}}"#
        }
        let page = try JSONDecoder().decode(
            YouVersionNoteCollection.self, from: Data(#"{"data":[\#(notes.joined(separator: ","))]}"#.utf8)
        )
        let draft = BibleReaderNoteDraft(
            references: [Self.verse], referenceTitle: "John 1:2", savedNotes: page.notes,
            isSavedNotesOnly: isSavedNotesOnly, account: nil, currentAccount: { nil }, deleteNote: { _ in }
        )
        viewModel.noteDraft = draft
        return draft
    }

    private func shownWindow(for draft: BibleReaderNoteDraft) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 800))
        window.rootViewController = UIHostingController(rootView: BibleReaderNotesDrawer(draft: draft).environment(viewModel))
        window.isHidden = false
        return window
    }

    private func settle(_ window: UIWindow) async throws {
        for _ in 0..<10 {
            window.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(50))
        }
    }

    private func isCardVisible(countFromEnd: Int, in window: UIWindow) throws -> Bool {
        let list = try #require(Self.descendants(of: window).compactMap { $0 as? UICollectionView }.first)
        let section = list.numberOfSections - 1
        let indexPath = IndexPath(item: list.numberOfItems(inSection: section) - countFromEnd, section: section)
        let card = try #require(list.layoutAttributesForItem(at: indexPath))
        return list.bounds.insetBy(dx: 0, dy: -1).contains(card.frame)
    }

    private static func descendants(of view: UIView) -> [UIView] {
        view.subviews + view.subviews.flatMap(descendants)
    }
}
#endif
