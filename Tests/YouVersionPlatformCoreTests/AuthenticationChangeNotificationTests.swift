import Foundation
import Testing
@testable import YouVersionPlatformCore

extension ConfigurationStateTests {
    @MainActor
    @Suite(.serialized)
    struct AuthenticationChangeNotificationTests {
        @Test func signInResetsHighlightsBeforeTheOpenChapterReloads() async {
            let original = YouVersionPlatformConfiguration.authData
            YouVersionPlatformConfiguration.clearAuthTokens()
            let sharedModel = BibleHighlightsViewModel.shared
            let sharedCache = BibleHighlightsCache.shared
            let customCache = BibleHighlightsCache()
            let api = MockBibleHighlightsAPIVM()
            let repository = BibleHighlightsRepository(api: api, shouldProcessQueueAutomatically: false)
            let customModel = BibleHighlightsViewModel(cache: customCache, repository: repository)
            let chapter = BibleReference(versionId: 1, bookId: "GEN", chapter: 1)
            let verse = BibleReference(versionId: 1, bookId: "GEN", chapter: 1, verse: 1)
            let savedHighlight = BibleHighlight(verse, color: "#00FF00")
            let initialGeneration = sharedCache.loadGeneration
            sharedCache.applyServerHighlights(for: chapter, highlights: [savedHighlight])
            customModel.addHighlights(references: [verse], color: "#FF0000")

            let stateChange = NotificationCenter.default.addObserver(
                forName: YouVersionPlatformConfiguration.authStateDidChangeNotification, object: nil, queue: nil
            ) { _ in
                MainActor.assumeIsolated {
                    #expect(sharedCache.highlights(overlapping: chapter).isEmpty)
                    #expect(!sharedModel.hasPendingOperations)
                    #expect(customModel.highlights(for: chapter).isEmpty)
                    #expect(!customModel.hasPendingOperations)
                    if !YouVersionAPI.isSignedIn {
                        #expect(!YouVersionAPI.hasPermission("highlights"))
                    }
                }
            }
            let authDataChange = NotificationCenter.default.addObserver(
                forName: YouVersionPlatformConfiguration.authDataDidChangeNotification, object: nil, queue: nil
            ) { _ in
                MainActor.assumeIsolated {
                    if YouVersionPlatformConfiguration.accessToken == "signed-in-test-token" {
                        customModel.ensureHighlightsForChapterLoaded(chapter, forceReload: true)
                    }
                }
            }
            defer {
                NotificationCenter.default.removeObserver(stateChange)
                NotificationCenter.default.removeObserver(authDataChange)
                YouVersionPlatformConfiguration.clearAuthTokens()
                if let original {
                    YouVersionPlatformConfiguration.saveAuthData(
                        accessToken: original.accessToken, refreshToken: original.refreshToken,
                        idToken: original.idToken, expiryDate: original.expiryDate, permissions: original.permissionValues
                    )
                }
            }
            api.mockGetHighlightsResult = [HighlightResponse(bibleId: 1, passageId: "GEN.1.1", color: "00FF00")]
            YouVersionPlatformConfiguration.saveAuthData(
                accessToken: "signed-in-test-token", refreshToken: nil, idToken: nil, expiryDate: nil,
                permissions: ["highlights"]
            )
            while customCache.isChapterLoading(chapter) {
                await Task.yield()
            }
            #expect(sharedCache.loadGeneration == initialGeneration + 1)
            #expect(customModel.highlights(for: chapter) == [savedHighlight])

            sharedModel.addHighlights(references: [verse], color: "#00FF00")
            customModel.addHighlights(references: [verse], color: "#FF0000")
            YouVersionPlatformConfiguration.saveAuthData(
                accessToken: "refreshed-test-token", refreshToken: nil, idToken: nil, expiryDate: nil
            )
            #expect(sharedCache.loadGeneration == initialGeneration + 1)
            #expect(sharedCache.highlights(overlapping: chapter) == [savedHighlight])
            #expect(sharedModel.hasPendingOperations)
            #expect(customModel.hasPendingOperations)

            YouVersionPlatformConfiguration.clearAuthTokens()
            #expect(sharedCache.loadGeneration == initialGeneration + 2)
            #expect(!customModel.hasPendingOperations)
        }

        @Test func replacingTheSignedInAccountResetsHighlightsAndPermissions() {
            let original = YouVersionPlatformConfiguration.authData
            defer {
                YouVersionPlatformConfiguration.clearAuthTokens()
                if let original {
                    YouVersionPlatformConfiguration.saveAuthData(
                        accessToken: original.accessToken, refreshToken: original.refreshToken,
                        idToken: original.idToken, expiryDate: original.expiryDate, permissions: original.permissionValues
                    )
                }
            }
            YouVersionPlatformConfiguration.clearAuthTokens()
            let firstIDToken = "header.\(Data(#"{"sub":"first"}"#.utf8).base64EncodedString()).signature"
            let refreshedIDToken = "header.\(Data(#"{"sub":"first","nonce":"new"}"#.utf8).base64EncodedString()).signature"
            let secondIDToken = "header.\(Data(#"{"sub":"second"}"#.utf8).base64EncodedString()).signature"
            YouVersionPlatformConfiguration.saveAuthData(
                accessToken: "first-token", refreshToken: nil, idToken: firstIDToken, expiryDate: nil,
                permissions: ["highlights"]
            )
            let reference = BibleReference(versionId: 1, bookId: "GEN", chapter: 1, verse: 1)
            let model = BibleHighlightsViewModel.shared
            model.addHighlights(references: [reference], color: "#00FF00")
            let initialGeneration = BibleHighlightsCache.shared.loadGeneration
            YouVersionPlatformConfiguration.saveAuthData(
                accessToken: "rotated-token", refreshToken: nil, idToken: refreshedIDToken, expiryDate: nil
            )
            #expect(BibleHighlightsCache.shared.loadGeneration == initialGeneration)
            #expect(model.hasPendingOperations)
            #expect(YouVersionAPI.hasPermission("highlights"))

            YouVersionPlatformConfiguration.saveAuthData(
                accessToken: "second-token", refreshToken: nil, idToken: secondIDToken, expiryDate: nil,
                permissions: ["profile"]
            )
            #expect(YouVersionAPI.Users.currentUserId == "second")
            #expect(BibleHighlightsCache.shared.loadGeneration == initialGeneration + 1)
            #expect(model.highlights(for: reference).isEmpty)
            #expect(!model.hasPendingOperations)
            #expect(YouVersionPlatformConfiguration.storedPermissions == ["profile"])
        }

        @Test(arguments: [true, false])
        func reauthorizationNotifiesAfterStoringChangedCredentialsOrPermissions(replacesToken: Bool) {
            let original = YouVersionPlatformConfiguration.authData
            defer {
                YouVersionPlatformConfiguration.clearAuthTokens()
                if let original {
                    YouVersionPlatformConfiguration.saveAuthData(
                        accessToken: original.accessToken, refreshToken: original.refreshToken,
                        idToken: original.idToken, expiryDate: original.expiryDate, permissions: original.permissionValues
                    )
                }
            }
            YouVersionPlatformConfiguration.clearAuthTokens()
            YouVersionPlatformConfiguration.saveAuthData(
                accessToken: "initial-test-access", refreshToken: nil, idToken: nil,
                expiryDate: Date().addingTimeInterval(3600), permissions: ["profile"]
            )
            let counter = NotificationCounter()
            let authorization = NotificationCenter.default.addObserver(
                forName: YouVersionPlatformConfiguration.authDataDidChangeNotification, object: nil, queue: nil
            ) { _ in
                MainActor.assumeIsolated {
                    counter.authorizationCount += 1
                    counter.hadReadAccessAtNotification = YouVersionAPI.hasPermission("read_notes")
                }
            }
            let signInState = NotificationCenter.default.addObserver(
                forName: YouVersionPlatformConfiguration.authStateDidChangeNotification, object: nil, queue: nil
            ) { _ in
                MainActor.assumeIsolated { counter.signInStateCount += 1 }
            }
            defer {
                NotificationCenter.default.removeObserver(authorization)
                NotificationCenter.default.removeObserver(signInState)
            }
            let replacementAccess = replacesToken ? "replacement-test-access" : "initial-test-access"
            let replacementPermissions = replacesToken ? ["profile"] : ["profile", "read_notes", "write_notes"]
            YouVersionPlatformConfiguration.saveAuthData(
                accessToken: replacementAccess, refreshToken: nil, idToken: nil,
                expiryDate: Date().addingTimeInterval(3600), permissions: replacementPermissions
            )
            YouVersionPlatformConfiguration.saveAuthData(
                accessToken: replacementAccess, refreshToken: nil, idToken: nil,
                expiryDate: Date().addingTimeInterval(7200), permissions: replacementPermissions
            )
            #expect(counter.authorizationCount == 1)
            #expect(counter.signInStateCount == 0)
            #expect(counter.hadReadAccessAtNotification == !replacesToken)
        }
    }

    @MainActor
    private final class NotificationCounter {
        var authorizationCount = 0
        var signInStateCount = 0
        var hadReadAccessAtNotification = false
    }
}
