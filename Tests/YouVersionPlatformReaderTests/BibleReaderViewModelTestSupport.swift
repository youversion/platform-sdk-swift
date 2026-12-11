import Foundation
import SwiftUI
import Testing
@testable import YouVersionPlatformCore
@testable import YouVersionPlatformReader
@testable import YouVersionPlatformUI

actor MockBibleVersionRepository: BibleVersionRepositoryProtocol {
    private var requestedVersionIds: [Int] = []
    private var thrownError: Error?

    func requestedIds() -> [Int] {
        requestedVersionIds
    }

    func setThrownError(_ error: Error?) {
        thrownError = error
    }

    func versionIfCached(_ id: Int) async throws -> BibleVersion? {
        nil
    }

    func version(withId id: Int) async throws -> BibleVersion {
        requestedVersionIds.append(id)
        if let thrownError {
            throw thrownError
        }
        return BibleReaderViewModelTestSupport.makeBibleVersion(id: id)
    }

    func downloadVersion(withId id: Int) async throws {
    }

    nonisolated func downloadStatus(for id: Int) -> BibleVersionRepository.BibleVersionDownloadStatus {
        .notDownloadable
    }

    func removeVersion(withId id: Int) async {
    }

    func removeUnpermittedVersions(permittedIds: Set<Int>) async {
    }
}

@MainActor
final class MockBibleHighlightsRepository: BibleHighlightsPendingOperationsReporting, BibleHighlightsPendingOperationsClearing {
    private(set) var queuedOperations: [PendingHighlightOperation] = []
    private(set) var requestedReferences: [[BibleReference]] = []
    var serverHighlights: [String: [BibleHighlight]] = [:]

    var hasPendingOperations: Bool {
        !queuedOperations.isEmpty
    }

    func highlights(for references: [BibleReference]) async throws -> [String: [BibleHighlight]] {
        requestedReferences.append(references)
        return serverHighlights
    }

    func queueOperation(_ operation: PendingHighlightOperation) {
        queuedOperations.append(operation)
    }

    func clearPendingOperations() {
        queuedOperations.removeAll()
    }
}

@MainActor
final class MockBibleReaderAuthenticationState {
    var isSignedIn: Bool

    init(isSignedIn: Bool) {
        self.isSignedIn = isSignedIn
    }
}

enum BibleReaderViewModelTestSupport {
    static let versionId = 3034
    static let referenceKey = "bible-reader-view--reference"
    static let displayIntroKey = "bible-reader-view--displayintro"
    static let showsFullChapterKey = "bible-reader-view--showsfullchapter"
    static let readerSettingsKey = "bible-reader-view--readersettings"
    static let recentSearchesKey = "bible-reader-view--recentsearches"

    /// Creates an isolated highlights model for a Reader test.
    @MainActor
    static func makeHighlightsViewModel(
        repository: MockBibleHighlightsRepository = MockBibleHighlightsRepository()
    ) -> BibleHighlightsViewModel {
        BibleHighlightsViewModel(
            cache: BibleHighlightsCache(),
            repository: repository,
            notificationCenter: NotificationCenter()
        )
    }

    @MainActor
    static func makeViewModel(
        reference: BibleReference? = BibleReference(versionId: versionId, bookId: "JHN", chapter: 1),
        showsFullChapter: Bool = false,
        highlightsRepository: MockBibleHighlightsRepository = MockBibleHighlightsRepository(),
        versionRepository: any BibleVersionRepositoryProtocol = MockBibleVersionRepository(),
        onVerseTap: ((BibleReference) -> Void)? = nil,
        isSignedIn: Bool = false,
        readIsSignedIn: (@MainActor () -> Bool)? = nil,
        hasValidToken: Bool? = nil,
        validateToken: (@MainActor () async -> Bool)? = nil,
        signOut: @escaping @MainActor () -> Void = {},
        hasPermission: @escaping @MainActor (String) -> Bool = { _ in false },
        readAccount: (@MainActor () -> BibleReaderAccount?)? = nil,
        noteIndicators: BibleNoteIndicatorsModel? = nil
    ) -> BibleReaderViewModel {
        let highlightsViewModel = makeHighlightsViewModel(repository: highlightsRepository)
        let versionsViewModel = BibleVersionsViewModel(versionRepository: versionRepository)
        let authentication = BibleReaderAuthentication(
            isSignedIn: { readIsSignedIn?() ?? isSignedIn },
            hasValidToken: {
                if let validateToken {
                    return await validateToken()
                }
                return hasValidToken ?? readIsSignedIn?() ?? isSignedIn
            },
            signOut: signOut,
            hasPermission: hasPermission,
            account: readAccount ?? {
                guard readIsSignedIn?() ?? isSignedIn else {
                    return nil
                }
                return makeAccount(userID: "reader-test-user")
            }
        )
        return if let reference {
            BibleReaderViewModel(
                reference: reference,
                showsFullChapter: showsFullChapter,
                highlightsViewModel: highlightsViewModel,
                versionsViewModel: versionsViewModel,
                onVerseTap: onVerseTap,
                authentication: authentication,
                noteIndicators: noteIndicators
            )
        } else {
            BibleReaderViewModel(
                highlightsViewModel: highlightsViewModel,
                versionsViewModel: versionsViewModel,
                onVerseTap: onVerseTap,
                authentication: authentication
            )
        }
    }

    static func makeAccount(userID: String, accessToken: String = "reader-tests") -> BibleReaderAccount {
        BibleReaderAccount(userID: userID, accessToken: accessToken, appKey: "reader-tests", apiHost: "api.youversion.com")
    }

    static func makeBibleVersion(id: Int, bookTitle: String = "John") -> BibleVersion {
        BibleVersion(
            id: id,
            abbreviation: "TEST",
            promotionalContent: nil,
            copyright: nil,
            languageTag: "en",
            localizedAbbreviation: "TST",
            localizedTitle: "Test Version",
            readerFooter: nil,
            readerFooterUrl: nil,
            title: "Test Version",
            organizationId: nil,
            bookCodes: ["JHN"],
            books: [
                BibleBook(
                    id: "JHN",
                    title: bookTitle,
                    fullTitle: bookTitle,
                    abbreviation: bookTitle,
                    canon: "nt",
                    chapters: (1...3).map { chapter in
                        BibleChapter(id: "JHN.\(chapter)", passageId: nil, title: "\(chapter)", verses: nil)
                    },
                    intro: nil
                ),
            ],
            textDirection: "ltr"
        )
    }

    static func clearReaderDefaults() {
        UserDefaults.standard.removeObject(forKey: referenceKey)
        UserDefaults.standard.removeObject(forKey: displayIntroKey)
        UserDefaults.standard.removeObject(forKey: showsFullChapterKey)
        UserDefaults.standard.removeObject(forKey: readerSettingsKey)
    }

    static func clearRecentSearches() {
        UserDefaults.standard.removeObject(forKey: recentSearchesKey)
    }

}

struct TestError: Error {}

struct StoredReaderSettings: Codable {
    let fontFamily: String?
    let fontSize: CGFloat?
    let lineSpacing: CGFloat?
    let colorTheme: Int?
}
