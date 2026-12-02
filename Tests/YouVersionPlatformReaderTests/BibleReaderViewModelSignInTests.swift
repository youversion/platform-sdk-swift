import Testing
@testable import YouVersionPlatformCore
@testable import YouVersionPlatformReader
@testable import YouVersionPlatformUI

@MainActor
@Suite(.serialized) struct BibleReaderViewModelSignInTests {
    private typealias Support = BibleReaderViewModelTestSupport

    @Test
    func handleVerseTapShowsDrawerWhenUnsignedOutAndSignInEnabled() {
        Support.clearReaderDefaults()
        let viewModel = Support.makeViewModel(isSignedIn: false)

        viewModel.handleVerseTap(
            reference: BibleReference(versionId: Support.versionId, bookId: "JHN", chapter: 3, verse: 16),
            actionType: "",
            footnotes: []
        )

        #expect(viewModel.showingSignInSheet == false)
        #expect(viewModel.showingVerseActionsDrawer)
        #expect(viewModel.selectedVerses.count == 1)
        #expect(viewModel.selectedVerses.first?.passageId == "JHN.3.16")
    }

    @Test
    func handleVerseTapDoesNothingWhenUnsignedOutAndSignInDisabled() {
        Support.clearReaderDefaults()
        let viewModel = Support.makeViewModel(isSignedIn: false)

        viewModel.handleVerseTap(
            reference: BibleReference(versionId: Support.versionId, bookId: "JHN", chapter: 3, verse: 16),
            actionType: "",
            footnotes: []
        )

        #expect(viewModel.showingSignInSheet == false)
        #expect(viewModel.showingVerseActionsDrawer)
        #expect(viewModel.selectedVerses.count == 1)
        #expect(viewModel.selectedVerses.first?.passageId == "JHN.3.16")
    }

    @Test
    func signInStartsFlowOnlyWhenSignedOut() {
        Support.clearReaderDefaults()
        let signedOutViewModel = Support.makeViewModel(isSignedIn: false)

        signedOutViewModel.signIn()

        #expect(signedOutViewModel.startSignInFlow)

        let signedInViewModel = Support.makeViewModel(isSignedIn: true)

        signedInViewModel.signIn()

        #expect(signedInViewModel.startSignInFlow == false)
    }

    @Test
    func signInReadsCurrentAuthenticationState() {
        Support.clearReaderDefaults()
        let authenticationState = MockBibleReaderAuthenticationState(isSignedIn: false)
        let viewModel = Support.makeViewModel(readIsSignedIn: { authenticationState.isSignedIn })
        authenticationState.isSignedIn = true

        viewModel.signIn()

        #expect(viewModel.startSignInFlow == false)
        #expect(viewModel.isSignedIn)
    }

    @Test
    func defaultReadersSeeEachOthersPendingHighlightEdits() {
        let reference = BibleReference(versionId: Support.versionId, bookId: "JHN", chapter: 3, verse: 16)
        let first = BibleReaderViewModel(reference: reference, versionsViewModel: BibleVersionsViewModel())
        let second = BibleReaderViewModel(reference: reference, versionsViewModel: BibleVersionsViewModel())

        #expect(first.highlightsViewModel === BibleHighlightsViewModel.shared)
        #expect(second.highlightsViewModel === first.highlightsViewModel)

        defer { first.highlightsViewModel.reset() }
        first.highlightsViewModel.addHighlights(references: [reference], color: "DDAAFF")
        second.signOut()
        #expect(second.showSignOutWithPendingHighlightsConfirmation)
    }

    @Test
    func signOutShowsPendingHighlightsConfirmationAndConfirmClearsStateAndHighlights() {
        Support.clearReaderDefaults()
        let authenticationState = MockBibleReaderAuthenticationState(isSignedIn: true)
        var didSignOut = false
        let viewModel = Support.makeViewModel(
            readIsSignedIn: { authenticationState.isSignedIn },
            signOut: {
                didSignOut = true
                authenticationState.isSignedIn = false
            }
        )
        let reference = BibleReference(versionId: Support.versionId, bookId: "JHN", chapter: 3, verse: 16)
        viewModel.highlightsViewModel.addHighlights(references: [reference], color: "DDAAFF")

        #expect(viewModel.isSignedIn)

        viewModel.signOut()
        #expect(viewModel.showSignOutWithPendingHighlightsConfirmation)

        viewModel.confirmPendingHighlightsSignOut()

        #expect(didSignOut)
        #expect(viewModel.isSignedIn == false)
        #expect(viewModel.highlightsViewModel.highlights(for: reference).isEmpty)
    }

    @Test(arguments: [false, true])
    func menuSignInStateUsesTokenValidationDespiteStoredToken(isValid: Bool) async {
        Support.clearReaderDefaults()
        let viewModel = Support.makeViewModel(isSignedIn: true, validateToken: { isValid })

        let isSignedInForMenu = await viewModel.updateSignInState()

        #expect(isSignedInForMenu == isValid)
    }

    @Test
    func updateSignInStateUsesAuthenticationState() async {
        Support.clearReaderDefaults()
        var didValidateToken = false
        let viewModel = Support.makeViewModel(validateToken: {
            didValidateToken = true
            return true
        })

        await viewModel.updateSignInState()

        #expect(didValidateToken)
    }
}
