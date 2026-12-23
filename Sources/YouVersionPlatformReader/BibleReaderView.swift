import AuthenticationServices
import SwiftUI
import YouVersionPlatformCore
import YouVersionPlatformUI

public struct BibleReaderView: View {
    static let contentHorizontalPadding: CGFloat = 30
    static let contentMaximumWidth: CGFloat = 700

    @State private var viewModel: BibleReaderViewModel?

    private let initialReference: BibleReference?
    private let readerNavigation: BibleReaderNavigation?
    private let showsFullChapter: Bool
    private let verseSelectionStyle: VerseSelectionStyle
    private let onVerseTap: ((BibleReference) -> Void)?
    private var preferredNavigationPlacement = BibleReaderNavigationPlacement.bottomBar
    private var navigationStackUsage = BibleReaderNavigationStackUsage.none
    private var usesAudioDrawer = false
    private var selectAudioBibles: YouVersionAudioBibleSelection?
    private var verseActions = BibleReaderVerseAction.defaults
    private var chapterHeaderBuilder: ((BibleChapterDescriptor) -> AnyView)?

    /// Creates a Bible reader view displaying `reference`.
    ///
    /// To restore the passage the user was last viewing instead, use
    /// ``restoringLastPassage(verseSelectionStyle:onVerseTap:readerNavigation:)``.
    ///
    /// - Parameters:
    ///   - reference: The Bible reference to display initially.
    ///   - verseSelectionStyle: Controls the visual style of the underline drawn
    ///     beneath selected verses. Defaults to ``VerseSelectionStyle/solid``.
    ///   - onVerseTap: An optional closure called when the user taps a verse.
    ///     When provided, the closure receives the tapped ``BibleReference`` and
    ///     the reader takes no further action — the host app is responsible for
    ///     handling the interaction. When `nil` (the default), tapping a verse
    ///     opens the verse drawer. Disabling sign-in hides Highlight and Save. Footnote taps
    ///     are always handled by the reader regardless of this closure.
    ///   - showsFullChapter: When `true`, the reader shows the full chapter and
    ///     scrolls to `reference`'s verse. When `false` (the default), it shows only
    ///     `reference`'s verse range — use this for passages that are just a
    ///     few verses, such as a plan day.
    ///   - readerNavigation: An optional ``BibleReaderNavigation`` used to move the reader
    ///     to a new passage from elsewhere in the app (for example, a "Read" button in
    ///     another tab).
    public init(
        reference: BibleReference,
        verseSelectionStyle: VerseSelectionStyle = .solid,
        onVerseTap: ((BibleReference) -> Void)? = nil,
        showsFullChapter: Bool = false,
        readerNavigation: BibleReaderNavigation? = nil
    ) {
        self.init(
            initialReference: reference,
            verseSelectionStyle: verseSelectionStyle,
            onVerseTap: onVerseTap,
            showsFullChapter: showsFullChapter,
            readerNavigation: readerNavigation
        )
    }

    /// Creates a Bible reader view that restores the passage the user was last
    /// viewing — the reference and its display mode — or shows John 1 when
    /// nothing has been saved yet.
    ///
    /// - Parameters:
    ///   - verseSelectionStyle: Controls the visual style of the underline drawn
    ///     beneath selected verses. Defaults to ``VerseSelectionStyle/solid``.
    ///   - onVerseTap: An optional closure called when the user taps a verse.
    ///     See ``init(reference:verseSelectionStyle:onVerseTap:showsFullChapter:readerNavigation:)``.
    ///   - readerNavigation: An optional ``BibleReaderNavigation`` used to move the reader
    ///     to a new passage from elsewhere in the app (for example, a "Read" button in
    ///     another tab).
    public static func restoringLastPassage(
        verseSelectionStyle: VerseSelectionStyle = .solid,
        onVerseTap: ((BibleReference) -> Void)? = nil,
        readerNavigation: BibleReaderNavigation? = nil
    ) -> BibleReaderView {
        BibleReaderView(
            initialReference: nil,
            verseSelectionStyle: verseSelectionStyle,
            onVerseTap: onVerseTap,
            showsFullChapter: false,
            readerNavigation: readerNavigation
        )
    }

    /// Sets the preferred navigation edge when horizontal host tab placement is absent or unavailable.
    /// The default is `.bottomBar`. Detected top or bottom tabs take precedence:
    /// the reader places its controls on the opposite edge.
    public func navigationPlacement(_ placement: BibleReaderNavigationPlacement) -> BibleReaderView {
        var copy = self
        copy.preferredNavigationPlacement = placement
        return copy
    }

    /// Describes how the reader may use a navigation stack supplied by your app.
    /// This modifier never creates a navigation stack. The default, `.none`, uses
    /// custom controls without changing the host's navigation bar.
    /// Use `.shared` to contribute native actions to the host toolbar while
    /// preserving the host's visibility and minimization settings. Use `.justForReader`
    /// for a dedicated stack: the reader hides the horizontal navigation bar and keeps
    /// the vertical toolbar visible, including when its custom controls collapse.
    public func usingNavigationStack(_ usage: BibleReaderNavigationStackUsage) -> BibleReaderView {
        var copy = self
        copy.navigationStackUsage = usage
        return copy
    }

    /// Chooses how Play presents audio. Defaults to ``BibleReaderAudioMode/lyrics``.
    /// Combine with ``audioBibleSelection(_:)`` to customize recording order in either mode.
    public func audioMode(_ mode: BibleReaderAudioMode) -> BibleReaderView {
        var copy = self
        copy.usesAudioDrawer = mode == .drawer
        return copy
    }

    /// Sets the recordings and their order in the Reader and Lyrics narrator picker.
    ///
    /// The selection receives the current audio reference and all catalog recordings for
    /// its Bible version in server order. Return the subset to offer, in your preferred
    /// order. The reader skips recordings that cannot play the reference and keeps the
    /// current narrator when eligible. An empty selection makes audio unavailable.
    ///
    /// Pass `nil` to use the server's ranking. Apply this directly to the reader before
    /// modifiers that return another view type. The reader applies the selection when
    /// it looks up audio for a reference.
    public func audioBibleSelection(_ selection: YouVersionAudioBibleSelection? = nil) -> BibleReaderView {
        var copy = self
        copy.selectAudioBibles = selection
        return copy
    }

    /// Returns a reader that renders `header` at the top of each chapter, above
    /// the verse text. The builder receives a ``BibleChapterDescriptor`` (the
    /// chapter reference, book name, and chapter label) and is rebuilt whenever
    /// the reader navigates to a different chapter. Use it to supply an
    /// app-specific heading — fonts, colors, and layout are entirely the host's,
    /// while the reader owns placement and width. Without this modifier the
    /// reader shows no header.
    public func chapterHeader<Header: View>(
        @ViewBuilder _ header: @escaping (BibleChapterDescriptor) -> Header
    ) -> BibleReaderView {
        var copy = self
        copy.chapterHeaderBuilder = { AnyView(header($0)) }
        return copy
    }

    /// Replaces the verse drawer's actions with the supplied ordered list.
    /// Use built-in presets to reorder or hide actions, and custom actions to add your own buttons.
    /// Disabling sign-in hides the built-in Highlight and Save actions.
    /// IDs must be unique. Omitting `.save` hides the built-in Notes composer entry point.
    ///
    /// To include future SDK defaults when adding a custom action, start with
    /// ``BibleReaderVerseAction/defaults``.
    ///
    /// ```swift
    /// reader.verseActions(BibleReaderVerseAction.defaults + [customAction])
    /// ```
    public func verseActions(_ actions: [BibleReaderVerseAction]) -> BibleReaderView {
        precondition(Set(actions.map(\.id)).count == actions.count, "Verse action IDs must be unique")
        var copy = self
        copy.verseActions = actions
        return copy
    }

    /// Creates a Bible reader view.
    ///
    /// - Parameters:
    ///   - reference: The Bible reference to display initially. When `nil`, the reader
    ///     restores the last-viewed reference or defaults to John 1.
    ///   - verseSelectionStyle: Controls the visual style of the underline drawn
    ///     beneath selected verses. Defaults to ``VerseSelectionStyle/solid``.
    ///   - onVerseTap: An optional closure called when the user taps a verse.
    ///     When provided, the closure receives the tapped ``BibleReference`` and
    ///     the reader takes no further action — the host app is responsible for
    ///     handling the interaction. When `nil` (the default), tapping a verse
    ///     opens the verse drawer. Disabling sign-in hides Highlight and Save. Footnote taps
    ///     are always handled by the reader regardless of this closure.
    ///   - showsFullChapter: When `true`, the reader shows the full chapter and
    ///     scrolls to `reference`'s verse. When `false` (the default), it shows only
    ///     `reference`'s verse range — use this for passages that are just a
    ///     few verses, such as a plan day.
    @available(*, deprecated, message: "Pass a non-optional reference, or use BibleReaderView.restoringLastPassage() to restore the last-viewed passage.")
    public init(reference: BibleReference? = nil,
                verseSelectionStyle: VerseSelectionStyle = .solid,
                onVerseTap: ((BibleReference) -> Void)? = nil,
                showsFullChapter: Bool = false
    ) {
        self.init(
            initialReference: reference,
            verseSelectionStyle: verseSelectionStyle,
            onVerseTap: onVerseTap,
            showsFullChapter: showsFullChapter,
            readerNavigation: nil
        )
    }

    private init(initialReference: BibleReference?,
                 verseSelectionStyle: VerseSelectionStyle,
                 onVerseTap: ((BibleReference) -> Void)?,
                 showsFullChapter: Bool,
                 readerNavigation: BibleReaderNavigation?
    ) {
        self.initialReference = initialReference
        self.readerNavigation = readerNavigation
        self.showsFullChapter = showsFullChapter
        self.verseSelectionStyle = verseSelectionStyle
        self.onVerseTap = onVerseTap
    }

    /// Creates a Bible reader view with sign-in configuration.
    ///
    /// - Parameters:
    ///   - reference: The Bible reference to display initially.
    ///   - appName: The name of the host app, shown in sign-in dialogs.
    ///   - signInMessage: A message displayed on the sign-in sheet.
    ///   - onVerseTap: An optional closure called when the user taps a verse.
    @available(*, deprecated, message: "Set appName and signInPromptMessage on YouVersionPlatformConfiguration instead.")
    public init(reference: BibleReference? = nil,
                appName: String,
                signInMessage: String,
                verseSelectionStyle: VerseSelectionStyle = .solid,
                onVerseTap: ((BibleReference) -> Void)? = nil
    ) {
        YouVersionPlatformConfiguration.configureSignIn(appName: appName, signInPromptMessage: signInMessage)
        self.init(
            initialReference: reference,
            verseSelectionStyle: verseSelectionStyle,
            onVerseTap: onVerseTap,
            showsFullChapter: false,
            readerNavigation: nil
        )
    }

    public var body: some View {
        Group {
            if let viewModel {
                ReaderContent(
                    viewModel: viewModel,
                    readerNavigation: readerNavigation,
                    chapterHeader: chapterHeaderBuilder,
                    verseActions: verseActions,
                    preferredNavigationPlacement: preferredNavigationPlacement,
                    navigationStackUsage: navigationStackUsage,
                    selectAudioBibles: selectAudioBibles
                )
                    .environment(\.readerAudioDrawerUXEnabled, usesAudioDrawer)
                    .modifier(ReaderNavigationEnvironmentModifier())
            } else {
                Color.clear
            }
        }
        .task {
            if viewModel == nil {
                viewModel = if let initialReference {
                    BibleReaderViewModel(
                        reference: initialReference,
                        showsFullChapter: showsFullChapter,
                        verseSelectionStyle: verseSelectionStyle,
                        onVerseTap: onVerseTap
                    )
                } else {
                    BibleReaderViewModel(
                        verseSelectionStyle: verseSelectionStyle,
                        onVerseTap: onVerseTap
                    )
                }
            }
        }
    }
}

private struct ReaderContent: View {
    @Bindable var viewModel: BibleReaderViewModel
    let readerNavigation: BibleReaderNavigation?
    let chapterHeader: ((BibleChapterDescriptor) -> AnyView)?
    let verseActions: [BibleReaderVerseAction]
    private let allowsVerseSelection: Bool
    let preferredNavigationPlacement: BibleReaderNavigationPlacement
    let navigationStackUsage: BibleReaderNavigationStackUsage
    let selectAudioBibles: YouVersionAudioBibleSelection?
    @Environment(\.readerTabLocation) private var tabLocation
    @Environment(\.readerHasVerticalToolbar) private var hasVerticalToolbar
    @Environment(\.readerAudioDrawerUXEnabled) private var usesAudioDrawer
#if !os(tvOS)
    @State private var contextProvider = ReaderAuthenticationContextProvider()
#endif

    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private let fontSettingsDetent = PresentationDetent.height(360)
    private let fontListDetent = PresentationDetent.height(480)
    @State private var selectedDetent = PresentationDetent.height(360)
    @State private var detents: Set<PresentationDetent> = [.height(360), .height(480)]
    @State private var verseScrollCoordinator: VerseScrollCoordinator
    @State private var isSignedIn = false
    @State private var audio = ReaderAudioViewModel()
    @State private var readAlong = ReadAlongTracking()
    @State private var lyricsPresentationID: UUID?
    @State private var revealedLyricsPresentationID: UUID?
    @Environment(\.scenePhase) private var scenePhase

    init(
        viewModel: BibleReaderViewModel,
        readerNavigation: BibleReaderNavigation?,
        chapterHeader: ((BibleChapterDescriptor) -> AnyView)?,
        verseActions: [BibleReaderVerseAction],
        preferredNavigationPlacement: BibleReaderNavigationPlacement,
        navigationStackUsage: BibleReaderNavigationStackUsage,
        selectAudioBibles: YouVersionAudioBibleSelection?
    ) {
        self.viewModel = viewModel
        self.readerNavigation = readerNavigation
        self.chapterHeader = chapterHeader
        let visibleActions = verseActions.visibleActions(isSignInEnabled: YouVersionPlatformConfiguration.isSignInEnabled)
        self.verseActions = visibleActions
        allowsVerseSelection = verseActions.isEmpty || !visibleActions.isEmpty
        self.preferredNavigationPlacement = preferredNavigationPlacement
        self.navigationStackUsage = navigationStackUsage
        self.selectAudioBibles = selectAudioBibles
        self._verseScrollCoordinator = State(initialValue: VerseScrollCoordinator(viewModel: viewModel))
    }

    var body: some View {
        let audioRequest = viewModel.audioRequest
        let isReaderCovered = lyricsPresentationID != nil && lyricsPresentationID == revealedLyricsPresentationID
        let reader = GeometryReader { geometry in
            let layout = ReaderNavigationLayout(
                preferredPlacement: preferredNavigationPlacement,
                navigationStackUsage: navigationStackUsage,
                tabLocation: tabLocation,
                hasVerticalToolbar: hasVerticalToolbar,
                showsPlayButton: audio.showsPlayButton,
                isCompact: geometry.size.width < ReaderNavigationLayout.compactWidth
            )
            let sharesTopTabRow = tabLocation == .top && !layout.usesSystemToolbar
            mainScroller
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .top, spacing: 0) {
                    if layout.placement == .topBar || (!layout.usesSystemToolbar && !sharesTopTabRow) {
                        ReaderNavigationBar(
                            layout: layout, isUpperBar: true, width: geometry.size.width, cornerInsets: navigationCornerInsets(geometry)
                        )
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if viewModel.showingVerseActionsDrawer && !verseActions.isEmpty {
                        verseActionDrawer.frame(maxWidth: BibleReaderView.contentMaximumWidth)
                    } else {
                        VStack(spacing: 0) {
                            if usesAudioDrawer && audio.readerChrome.showsDrawer {
                                ReaderAudioDrawer(navigation: audioNavigation, isInLyrics: false)
                                    .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                            }
                            if layout.placement == .bottomBar {
                                ReaderNavigationBar(layout: layout, isUpperBar: false, width: geometry.size.width)
                            }
                        }
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: audio.readerChrome.showsDrawer)
                    }
                }
                .modifier(ReaderToolbarModifier(layout: layout, showsReaderActions: !isReaderCovered))
                .modifier(ReaderPickerPresentationModifier())
                .overlay(alignment: .top) {
                    viewModel.readerCanvasPrimaryColor
                        .frame(height: geometry.safeAreaInsets.top)
                        .offset(y: -geometry.safeAreaInsets.top)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .overlay {
                    if sharesTopTabRow {
                        let actionRowTopSpacing = geometry.safeAreaInsets.top - ReaderNavigationBar.actionRowHeight
                            - ReaderNavigationBar.assumedTopTabRowBottomSpacing
                        // Extends the overlay's hit-testing region into the host's top safe area.
                        // Keeps the action row immediately above the reading content, beside the tabs.
                        VStack(spacing: 0) {
                            Color.clear
                                .frame(height: max(0, actionRowTopSpacing))
                                .allowsHitTesting(false)
                            ReaderNavigationBar(
                                layout: layout, isUpperBar: true, width: geometry.size.width, cornerInsets: navigationCornerInsets(geometry)
                            )
                            Spacer(minLength: 0)
                        }
                        .ignoresSafeArea(.container, edges: .top)
                    }
                }
        }
        ZStack {
            reader
                .opacity(isReaderCovered ? 0 : 1)
                .accessibilityHidden(audio.showsLyrics)
                .allowsHitTesting(!audio.showsLyrics)

            if let lyricsPresentationID {
                ReaderLyricsView(
                    navigation: audioNavigation,
                    showsText: reduceMotion || revealedLyricsPresentationID == lyricsPresentationID
                )
                .transition(reduceMotion ? .opacity : .move(edge: .trailing))
                .zIndex(1)
            }
        }
        .onChange(of: audio.showsLyrics) { _, showsLyrics in
            let presentationID = showsLyrics ? UUID() : nil
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                lyricsPresentationID = presentationID
            } completion: {
                if let presentationID, lyricsPresentationID == presentationID {
                    revealedLyricsPresentationID = presentationID
                }
            }
        }
        .foregroundStyle(viewModel.readerTextPrimaryColor)
        .background(viewModel.readerCanvasPrimaryColor)
        .task(id: audioRequest) {
            await audio.update(for: audioRequest, selection: selectAudioBibles)
        }
        .onChange(of: audio.completedChapter) { _, completedChapter in
            if let completedChapter, completedChapter == audio.completedChapter && completedChapter == viewModel.audioReference,
               let next = viewModel.adjacentChapter(isNext: true) {
                moveAudio(to: next, shouldPlay: true)
            }
        }
        .onDisappear(perform: closeAudio)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                closeAudio()
            }
        }
        .environment(audio)
        .alert(
            String.localized("signOutQuestion"),
            isPresented: $viewModel.showSignOutConfirmation
        ) {
            Button(String.localized("signOut"), role: .destructive) { viewModel.confirmSignOut() }
            Button(String.localized("cancel"), role: .cancel) { }
        } message: {
            Text(String.localized("signOutExplanation"))
        }
        .alert(
            String.localized("signOutPendingHighlightsQuestion"),
            isPresented: $viewModel.showSignOutWithPendingHighlightsConfirmation
        ) {
            Button(String.localized("signOutPendingHighlightsConfirm"), role: .destructive) { viewModel.confirmPendingHighlightsSignOut() }
            Button(String.localized("cancel"), role: .cancel) { }
        } message: {
            Text(String.localized("signOutPendingHighlightsExplanation"))
        }
        .alert(
            String.localized("dataExchangeHighlightsQuestion"),
            isPresented: $viewModel.showingDataExchangeConfirmation
        ) {
            Button(String.localized("cancel"), role: .cancel) { viewModel.cancelDataExchangePrompt() }
            Button(String.localized("dataExchangeContinue")) { viewModel.confirmDataExchangePrompt() }
        } message: {
            Text(String.localized("dataExchangeHighlightsExplanation"))
        }
        .sheet(item: $viewModel.noteDraft, onDismiss: {
            if viewModel.noteDraft == nil {
                viewModel.removeVerseSelection()
            }
        }) { draft in
            BibleReaderNotesDrawer(draft: draft)
                .environment(viewModel)
                .presentationDragIndicator(.visible)
                .presentationBackground(viewModel.readerCanvasPrimaryColor)
        }
        .sheet(isPresented: $viewModel.showingFontSettings, content: {
            fontSettingsSheet
        })
        .sheet(isPresented: $viewModel.showingFootnotes, content: {
            BibleReaderFootnotesView()
                .foregroundStyle(viewModel.readerTextPrimaryColor)
                .presentationBackground(viewModel.readerCanvasPrimaryColor)
                .presentationDragIndicator(.visible)
                .presentationDetents([.medium, .large])
        })
        .sheet(isPresented: $viewModel.showingIntroFootnoteSheet, content: {
            BibleReaderIntroFootnoteView()
                .foregroundStyle(viewModel.readerTextPrimaryColor)
                .presentationBackground(viewModel.readerCanvasPrimaryColor)
                .presentationDragIndicator(.visible)
                .presentationDetents([.height(250), .medium, .large])
        })
        .sheet(isPresented: $viewModel.showingSignInSheet, onDismiss: { viewModel.cancelSignInPrompt() }) {
            signInView
        }
        .sheet(isPresented: $viewModel.showingSearchSheet) {
            BibleReaderSearchView()
                .environment(viewModel)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .onChange(of: viewModel.startSignInFlow) { _, newValue in
            // TODO: move this to the viewModel
            if newValue {
#if os(tvOS)
                viewModel.startSignIn()
#else
                viewModel.startSignIn(contextProvider: contextProvider)
#endif
            }
        }
        .onChange(of: viewModel.startDataExchangeFlow) { _, newValue in
            if newValue {
#if os(tvOS)
                viewModel.startDataExchange()
#else
                viewModel.startDataExchange(contextProvider: contextProvider)
#endif
            }
        }
        .onChange(of: reduceMotion, initial: true) { _, newValue in
            viewModel.isReduceMotionEnabled = newValue
        }
        .onChange(of: colorScheme, initial: true) { _, newValue in
            viewModel.colorScheme = newValue
        }
        .onChange(of: readerNavigation?.pendingRequest) { _, _ in
            if let readerNavigation {
                viewModel.handleNavigationRequest(from: readerNavigation)
            }
        }
        .onAppear {
            if let readerNavigation {
                viewModel.handleNavigationRequest(from: readerNavigation)
            }
        }
        .task {
            await updateSignInState()
        }
        .onReceive(
            NotificationCenter.default.publisher(for: YouVersionPlatformConfiguration.authDataDidChangeNotification)
                .receive(on: RunLoop.main)
        ) { _ in
            viewModel.notesAuthenticationDidChange()
            Task {
                await updateSignInState()
            }
        }
        .environment(\.readerIsSignedIn, isSignedIn)
        .environment(viewModel)
        .environment(\.colorScheme, viewModel.colorTheme?.colorScheme ?? .dark)
    }

    private var audioNavigation: ReaderAudioDrawer.Navigation {
        guard let reference = viewModel.audioReference, reference.verseStart == nil else {
            return .verses
        }
        return .chapters(destination: viewModel.adjacentChapter(isNext:), navigate: { moveAudio(to: $0) })
    }

    private func moveAudio(to reference: BibleReference, shouldPlay: Bool? = nil) {
        audio.prepareChapterChange(to: reference, shouldPlay: shouldPlay)
        viewModel.goToAudioChapter(reference)
    }

    /// Keeps both menu presentations current even while their contents are not mounted.
    private func updateSignInState() async {
        isSignedIn = await viewModel.updateSignInState()
    }

    // MARK: - Helper views
    private var progressView: some View {
        ProgressView()
            .tint(viewModel.readerTextMutedColor)
            .padding(.vertical, 48)
    }

    private func navigationCornerInsets(_ geometry: GeometryProxy) -> EdgeInsets {
#if compiler(>=6.2)
        if #available(iOS 26.0, macOS 26.0, tvOS 26.0, visionOS 26.0, *) {
            let corners = geometry.containerCornerInsets
            let safe = geometry.safeAreaInsets
            return EdgeInsets(
                top: 0,
                leading: corners.topLeading.height > safe.top ? max(0, corners.topLeading.width - safe.leading) : 0,
                bottom: 0,
                trailing: corners.topTrailing.height > safe.top ? max(0, corners.topTrailing.width - safe.trailing) : 0
            )
        }
#endif
        return EdgeInsets()
    }

    private var fontSettingsSheet: some View {
        Group {
            if viewModel.showingFontList {
                BibleReaderFontListView()
            } else {
                BibleReaderFontSettingsView()
            }
        }
        .onChange(of: viewModel.showingFontList) {
            withAnimation(reduceMotion ? nil : .easeInOut) {
                selectedDetent = viewModel.showingFontList ? fontListDetent : fontSettingsDetent
            }
        }
        .foregroundStyle(viewModel.readerTextPrimaryColor)
        .presentationDragIndicator(.visible)
        .presentationDetents(detents, selection: $selectedDetent)
        .presentationBackground(viewModel.readerCanvasPrimaryColor)
    }

    private var signInView: some View {
        SignInWithYouVersionView(
            textPrimaryColor: viewModel.readerTextPrimaryColor,
            borderPrimaryColor: viewModel.readerBorderPrimaryColor,
            buttonPrimaryColor: viewModel.readerButtonPrimaryColor,
            borderSecondaryColor: viewModel.readerBorderSecondaryColor,
            buttonSecondaryColor: viewModel.readerButtonSecondaryColor,
            onSignIn: {
                viewModel.signIn()
                viewModel.showingSignInSheet = false
            },
            onDismiss: {
                viewModel.showingSignInSheet = false
            }
        )
        .foregroundStyle(viewModel.readerTextPrimaryColor)
        .presentationDetents([.fraction(0.80)])
        .presentationDragIndicator(.visible)
        .presentationBackground(viewModel.readerCanvasPrimaryColor)
    }

    private var verseActionDrawer: some View {
        BibleReaderDrawer(actions: verseActions)
            .presentationDetents([PresentationDetent.height(160)])
        .presentationDragIndicator(.visible)
        .presentationBackground(viewModel.readerCanvasPrimaryColor)
    }

    private var bibleCopyrightBlock: some View {
        VStack(alignment: .center) {
            if let version = viewModel.version {
                Text(version.copyright ?? version.promotionalContent ?? "")
                    .multilineTextAlignment(.center)
                    .font(.caption2)
                    .foregroundStyle(viewModel.readerTextMutedColor)
                    .padding(4)
                    .padding(.horizontal, 36)
                if let urlText = version.readerFooterUrl,
                   let url = URL(string: urlText) {
                    Button {
                        openURL(url)
                    } label: {
                        Image(systemName: "info.circle")
                            .font(.caption2)
                            .foregroundStyle(viewModel.readerTextPrimaryColor)
                        Text(String.localized("learnMore"))
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundStyle(viewModel.readerTextPrimaryColor)
                    }
                }
            }
        }
    }

    /// Describes the currently displayed chapter for the host's chapter header.
    /// The chapter label comes from the version's chapter metadata (which may be
    /// non-numeric), falling back to the numeric index when metadata is missing.
    private var chapterDescriptor: BibleChapterDescriptor {
        let reference = viewModel.reference
        return BibleChapterDescriptor(
            reference: reference,
            bookName: viewModel.version?.bookName(reference.bookId) ?? reference.bookId,
            chapterLabel: viewModel.chapterMetadata?.title ?? String(reference.chapter)
        )
    }

    private var keepsAudioControlsVisible: Bool {
        usesAudioDrawer && audio.hasOpenedAudio
    }

    private func closeAudio() {
        audio.close()
        readAlong.resetSession()
    }

    private var mainScroller: some View {
        ScrollViewReader { scrollProxy in
            ScrollView {
                if viewModel.version != nil {
                    VStack(alignment: .leading) {
                        if viewModel.showBookIntro {
                            BibleReaderIntroView()
                        } else {
                            if let chapterHeader {
                                chapterHeader(chapterDescriptor)
                            }
                            BibleTextView(
                                viewModel.showsFullChapter ? viewModel.reference.chapterReference : viewModel.reference,
                                textOptions: viewModel.textOptions,
                                selectedVerses: $viewModel.selectedVerses,
                                onVerseTap: { reference, actionType, footnotes, footnoteId in
                                    viewModel.handleVerseTap(
                                        reference: reference, actionType: actionType, footnotes: footnotes,
                                        allowsVerseSelection: allowsVerseSelection
                                    )
                                },
                                focusedReference: viewModel.focusedReference
                            )
                            .withNoteIndicators(model: viewModel.noteIndicators, onSelected: { reference, notes in
                                viewModel.showNotes(for: reference, notes: notes)
                            })
                        }
                        VStack(alignment: .center) {
                            bibleCopyrightBlock
                                .frame(maxWidth: BibleReaderView.contentMaximumWidth)
                        }
                    }
                    .frame(maxWidth: BibleReaderView.contentMaximumWidth)
                    .modifier(ReadAlongMarker(tracking: readAlong, scrollProxy: scrollProxy))
                    .padding(.vertical)
                    .padding(.horizontal, BibleReaderView.contentHorizontalPadding)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .id("topOfContent")
                    // Hide the content until the verse scroll lands
                    // to avoid flashing.
                    .opacity(verseScrollCoordinator.isScrollPending ? 0 : 1)
                    .overlay(alignment: .top) {
                        if verseScrollCoordinator.isScrollPending {
                            progressView
                        }
                    }
                    .background(alignment: .top) {
                        if #unavailable(iOS 18.0, macOS 15.0, tvOS 18.0) {
                            Color.clear
                                .onGeometryChange(for: CGFloat.self) { proxy in
                                    proxy.frame(in: .named("scrollView")).minY
                                } action: { newOffset in
                                    readAlong.trackDeceleration()
                                    viewModel.handleScroll(offset: newOffset, keepsChromeVisible: keepsAudioControlsVisible)
                                }
                        }
                    }
                    // Tap anywhere in the reader to clear a focused reference.
                    .simultaneousGesture(
                        viewModel.focusedReference != nil
                            ? TapGesture().onEnded { viewModel.clearFocus() }
                            : nil
                    )
                } else {
                    progressView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .modifier(ReadAlongViewport(tracking: readAlong))
            .modifier(ReaderScrollTracking(viewModel: viewModel, keepsChromeVisible: keepsAudioControlsVisible))
            .onPreferenceChange(ChapterScrollAnchorsKey.self) { anchors in
                verseScrollCoordinator.handleAnchors(anchors) { scrollProxy.scrollTo($0, anchor: .top) }
            }
            .onChange(of: viewModel.scrollAction, initial: true) { _, action in
                switch action {
                case .top:
                    scrollProxy.scrollTo("topOfContent", anchor: .top)
                    // Mark the scroll consumed so a later navigation can re-arm it, but keep
                    // chrome suppressed until the scroll animation settles before finishing.
                    viewModel.clearScrollAction()
                    Task { @MainActor in
                        // swiftlint:disable:next common_debug_statements
                        try? await Task.sleep(for: .seconds(0.5))
                        // Scroll already consumed above; only end the chapter change.
                        viewModel.finishChapterChange(clearingScroll: false)
                    }
                case .reference:
                    verseScrollCoordinator.handleScrollTarget { scrollProxy.scrollTo($0, anchor: .top) }
                case .none:
                    break
                }
            }
        }
    }

}

#Preview {
    BibleReaderView(
        reference: BibleReference(versionId: 3034, bookId: "PSA", chapter: 117)
    )
    .environment(BibleReaderViewModel.preview)
}

#if !os(tvOS)
final class ReaderAuthenticationContextProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
#if canImport(UIKit)
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first
        else {
            return ASPresentationAnchor()
        }
        return window
#else
        return ASPresentationAnchor()
#endif
    }
}
#endif
