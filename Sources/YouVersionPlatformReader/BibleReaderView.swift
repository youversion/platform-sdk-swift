import AuthenticationServices
import SwiftUI
import YouVersionPlatformCore
import YouVersionPlatformUI

public struct BibleReaderView: View {
    @State private var viewModel: BibleReaderViewModel?

    private let initialReference: BibleReference?
    private let readerNavigation: BibleReaderNavigation?
    private let showsFullChapter: Bool
    private let verseSelectionStyle: VerseSelectionStyle
    private let onVerseTap: ((BibleReference) -> VerseTapResponse)?
    private let onNoteIndicatorTap: ((BibleReference) -> Void)?
    private let onCollectibleTap: ((String) -> Void)?
    private let onReferenceChange: ((BibleReference) -> Void)?
    private let onChapterComplete: ((BibleReference) -> Void)?
    private let audioActiveIndicatorColor: Color?
    private let externalSelectedVerses: Binding<Set<BibleReference>>?
    private let audioActiveReference: BibleReference?
    private var chapterHeaderBuilder: ((BibleChapterDescriptor) -> AnyView)?
    private var readingStatusHandler: ((ChapterReadingStatus) -> Void)?
    private(set) var isSearchHidden = false

    /// Creates a Bible reader view displaying `reference`.
    ///
    /// To restore the passage the user was last viewing instead, use
    /// ``restoringLastPassage(selectedVerses:verseSelectionStyle:onVerseTap:onNoteIndicatorTap:onCollectibleTap:onReferenceChange:onChapterComplete:audioActiveReference:audioActiveIndicatorColor:readerNavigation:)``.
    ///
    /// - Parameters:
    ///   - reference: The Bible reference to display initially.
    ///   - selectedVerses: An optional binding to the set of selected verses. When
    ///     provided, the client can read which verses are selected and clear the
    ///     selection programmatically (e.g. on sheet dismiss). The SDK updates this
    ///     binding whenever the internal selection changes.
    ///   - verseSelectionStyle: Controls the visual style of the underline drawn
    ///     beneath selected verses. Defaults to ``VerseSelectionStyle/solid``.
    ///   - onVerseTap: An optional closure called when the user taps a verse.
    ///     When provided, the closure receives the tapped ``BibleReference`` and
    ///     the reader takes no further action — the host app is responsible for
    ///     handling the interaction. When `nil` (the default), tapping a verse
    ///     triggers the built-in sign-in prompt for unauthenticated users (unless
    ///     sign-in is disabled via ``YouVersionPlatformConfiguration/isSignInEnabled``)
    ///     or opens the verse actions drawer for authenticated users. Footnote taps
    ///     are always handled by the reader regardless of this closure.
    ///   - showsFullChapter: When `true`, the reader shows the full chapter and
    ///     scrolls to `reference`'s verse. When `false` (the default), it shows only
    ///     `reference`'s verse range — use this for passages that are just a
    ///     few verses, such as a plan day.
    ///   - onNoteIndicatorTap: An optional closure called when the user taps a verse
    ///     that has a note indicator (pencil icon) and is not already selected. When
    ///     provided, the SDK calls this instead of `onVerseTap` for those taps.
    ///   - onCollectibleTap: An optional closure called when the user taps a highlighted
    ///     collectible term (see ``BibleTermHighlightsCache``). The closure receives the
    ///     opaque `id` supplied with the ``BibleTermHighlight``. Collectible term taps are
    ///     routed separately from verse, footnote, and cross-reference taps.
    ///   - onReferenceChange: An optional closure called whenever the displayed
    ///     chapter reference changes — for example when the user taps the
    ///     next/previous chapter buttons or picks a new book/chapter from the header.
    ///   - onChapterComplete: An optional closure called once when the bottom of
    ///     the chapter content scrolls into the viewport — i.e. the reader has
    ///     reached the end of the chapter. For chapters shorter than the
    ///     viewport, this fires as soon as the chapter is displayed. Fires at
    ///     most once per chapter; resets when the reader navigates to a
    ///     different chapter. A jump that skips the text — scrolling to a verse
    ///     below the chapter's start, or audio follow-along — suppresses it
    ///     until the reader scrolls back to the chapter's top.
    ///   - audioActiveReference: The verse currently being narrated by audio
    ///     playback. When this value changes, the reader auto-scrolls to keep
    ///     the active verse visible. Pass `nil` when audio is not playing.
    ///   - audioActiveIndicatorColor: The color of the vertical bar drawn next
    ///     to the verse being narrated. Pass `nil` to hide the indicator.
    ///   - readerNavigation: An optional ``BibleReaderNavigation`` used to move the reader
    ///     to a new passage from elsewhere in the app (for example, a "Read" button in
    ///     another tab).
    public init(reference: BibleReference,
                selectedVerses: Binding<Set<BibleReference>>? = nil,
                verseSelectionStyle: VerseSelectionStyle = .solid,
                onVerseTap: ((BibleReference) -> VerseTapResponse)? = nil,
                showsFullChapter: Bool = false,
                onNoteIndicatorTap: ((BibleReference) -> Void)? = nil,
                onCollectibleTap: ((String) -> Void)? = nil,
                onReferenceChange: ((BibleReference) -> Void)? = nil,
                onChapterComplete: ((BibleReference) -> Void)? = nil,
                audioActiveReference: BibleReference? = nil,
                audioActiveIndicatorColor: Color? = nil,
                readerNavigation: BibleReaderNavigation? = nil
    ) {
        self.init(
            initialReference: reference,
            selectedVerses: selectedVerses,
            verseSelectionStyle: verseSelectionStyle,
            onVerseTap: onVerseTap,
            showsFullChapter: showsFullChapter,
            onNoteIndicatorTap: onNoteIndicatorTap,
            onCollectibleTap: onCollectibleTap,
            onReferenceChange: onReferenceChange,
            onChapterComplete: onChapterComplete,
            audioActiveReference: audioActiveReference,
            audioActiveIndicatorColor: audioActiveIndicatorColor,
            readerNavigation: readerNavigation
        )
    }

    /// Creates a Bible reader view that restores the passage the user was last
    /// viewing — the reference and its display mode — or shows John 1 when
    /// nothing has been saved yet.
    ///
    /// - Parameters:
    ///   - selectedVerses: An optional binding to the set of selected verses. When
    ///     provided, the client can read which verses are selected and clear the
    ///     selection programmatically (e.g. on sheet dismiss). The SDK updates this
    ///     binding whenever the internal selection changes.
    ///   - verseSelectionStyle: Controls the visual style of the underline drawn
    ///     beneath selected verses. Defaults to ``VerseSelectionStyle/solid``.
    ///   - onVerseTap: An optional closure called when the user taps a verse.
    ///     See ``init(reference:selectedVerses:verseSelectionStyle:onVerseTap:showsFullChapter:onNoteIndicatorTap:onCollectibleTap:onReferenceChange:onChapterComplete:audioActiveReference:audioActiveIndicatorColor:readerNavigation:)``.
    ///   - onNoteIndicatorTap: An optional closure called when the user taps a verse
    ///     that has a note indicator (pencil icon) and is not already selected. When
    ///     provided, the SDK calls this instead of `onVerseTap` for those taps.
    ///   - onCollectibleTap: An optional closure called when the user taps a highlighted
    ///     collectible term (see ``BibleTermHighlightsCache``). The closure receives the
    ///     opaque `id` supplied with the ``BibleTermHighlight``. Collectible term taps are
    ///     routed separately from verse, footnote, and cross-reference taps.
    ///   - onReferenceChange: An optional closure called whenever the displayed
    ///     chapter reference changes — for example when the user taps the
    ///     next/previous chapter buttons or picks a new book/chapter from the header.
    ///   - onChapterComplete: An optional closure called once when the bottom of
    ///     the chapter content scrolls into the viewport — i.e. the reader has
    ///     reached the end of the chapter. For chapters shorter than the
    ///     viewport, this fires as soon as the chapter is displayed. Fires at
    ///     most once per chapter; resets when the reader navigates to a
    ///     different chapter. A jump that skips the text — scrolling to a verse
    ///     below the chapter's start, or audio follow-along — suppresses it
    ///     until the reader scrolls back to the chapter's top.
    ///   - audioActiveReference: The verse currently being narrated by audio
    ///     playback. When this value changes, the reader auto-scrolls to keep
    ///     the active verse visible. Pass `nil` when audio is not playing.
    ///   - audioActiveIndicatorColor: The color of the vertical bar drawn next
    ///     to the verse being narrated. Pass `nil` to hide the indicator.
    ///   - readerNavigation: An optional ``BibleReaderNavigation`` used to move the reader
    ///     to a new passage from elsewhere in the app (for example, a "Read" button in
    ///     another tab).
    public static func restoringLastPassage(
        selectedVerses: Binding<Set<BibleReference>>? = nil,
        verseSelectionStyle: VerseSelectionStyle = .solid,
        onVerseTap: ((BibleReference) -> VerseTapResponse)? = nil,
        onNoteIndicatorTap: ((BibleReference) -> Void)? = nil,
        onCollectibleTap: ((String) -> Void)? = nil,
        onReferenceChange: ((BibleReference) -> Void)? = nil,
        onChapterComplete: ((BibleReference) -> Void)? = nil,
        audioActiveReference: BibleReference? = nil,
        audioActiveIndicatorColor: Color? = nil,
        readerNavigation: BibleReaderNavigation? = nil
    ) -> BibleReaderView {
        BibleReaderView(
            initialReference: nil,
            selectedVerses: selectedVerses,
            verseSelectionStyle: verseSelectionStyle,
            onVerseTap: onVerseTap,
            showsFullChapter: false,
            onNoteIndicatorTap: onNoteIndicatorTap,
            onCollectibleTap: onCollectibleTap,
            onReferenceChange: onReferenceChange,
            onChapterComplete: onChapterComplete,
            audioActiveReference: audioActiveReference,
            audioActiveIndicatorColor: audioActiveIndicatorColor,
            readerNavigation: readerNavigation
        )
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

    /// Returns a reader that reports where counting the shown chapter as read stands,
    /// each time it changes.
    public func onChapterReadingStatusChange(
        _ action: @escaping (ChapterReadingStatus) -> Void
    ) -> BibleReaderView {
        var copy = self
        copy.readingStatusHandler = action
        return copy
    }

    /// Returns a reader that hides or shows the search button in its header.
    /// Use it when the host app provides its own Bible search. The reader shows
    /// the search button by default.
    public func searchHidden(_ isHidden: Bool = true) -> BibleReaderView {
        var copy = self
        copy.isSearchHidden = isHidden
        return copy
    }

    /// Creates a Bible reader view.
    ///
    /// - Parameters:
    ///   - reference: The Bible reference to display initially. When `nil`, the reader
    ///     restores the last-viewed reference or defaults to John 1.
    ///   - selectedVerses: An optional binding to the set of selected verses. When
    ///     provided, the client can read which verses are selected and clear the
    ///     selection programmatically (e.g. on sheet dismiss). The SDK updates this
    ///     binding whenever the internal selection changes.
    ///   - verseSelectionStyle: Controls the visual style of the underline drawn
    ///     beneath selected verses. Defaults to ``VerseSelectionStyle/solid``.
    ///   - onVerseTap: An optional closure called when the user taps a verse.
    ///     When provided, the closure receives the tapped ``BibleReference`` and
    ///     the reader takes no further action — the host app is responsible for
    ///     handling the interaction. When `nil` (the default), tapping a verse
    ///     triggers the built-in sign-in prompt for unauthenticated users (unless
    ///     sign-in is disabled via ``YouVersionPlatformConfiguration/isSignInEnabled``)
    ///     or opens the verse actions drawer for authenticated users. Footnote taps
    ///     are always handled by the reader regardless of this closure.
    ///   - showsFullChapter: When `true`, the reader shows the full chapter and
    ///     scrolls to `reference`'s verse. When `false` (the default), it shows only
    ///     `reference`'s verse range — use this for passages that are just a
    ///     few verses, such as a plan day.
    ///   - onNoteIndicatorTap: An optional closure called when the user taps a verse
    ///     that has a note indicator (pencil icon) and is not already selected. When
    ///     provided, the SDK calls this instead of `onVerseTap` for those taps.
    ///   - onCollectibleTap: An optional closure called when the user taps a highlighted
    ///     collectible term (see ``BibleTermHighlightsCache``). The closure receives the
    ///     opaque `id` supplied with the ``BibleTermHighlight``. Collectible term taps are
    ///     routed separately from verse, footnote, and cross-reference taps.
    ///   - onReferenceChange: An optional closure called whenever the displayed
    ///     chapter reference changes — for example when the user taps the
    ///     next/previous chapter buttons or picks a new book/chapter from the header.
    ///   - onChapterComplete: An optional closure called once when the bottom of
    ///     the chapter content scrolls into the viewport — i.e. the reader has
    ///     reached the end of the chapter. For chapters shorter than the
    ///     viewport, this fires as soon as the chapter is displayed. Fires at
    ///     most once per chapter; resets when the reader navigates to a
    ///     different chapter. A jump that skips the text — scrolling to a verse
    ///     below the chapter's start, or audio follow-along — suppresses it
    ///     until the reader scrolls back to the chapter's top.
    ///   - audioActiveReference: The verse currently being narrated by audio
    ///     playback. When this value changes, the reader auto-scrolls to keep
    ///     the active verse visible. Pass `nil` when audio is not playing.
    ///   - audioActiveIndicatorColor: The color of the vertical bar drawn next
    ///     to the verse being narrated. Pass `nil` to hide the indicator.
    @available(*, deprecated, message: "Pass a non-optional reference, or use BibleReaderView.restoringLastPassage() to restore the last-viewed passage.")
    public init(reference: BibleReference? = nil,
                selectedVerses: Binding<Set<BibleReference>>? = nil,
                verseSelectionStyle: VerseSelectionStyle = .solid,
                onVerseTap: ((BibleReference) -> VerseTapResponse)? = nil,
                showsFullChapter: Bool = false,
                onNoteIndicatorTap: ((BibleReference) -> Void)? = nil,
                onCollectibleTap: ((String) -> Void)? = nil,
                onReferenceChange: ((BibleReference) -> Void)? = nil,
                onChapterComplete: ((BibleReference) -> Void)? = nil,
                audioActiveReference: BibleReference? = nil,
                audioActiveIndicatorColor: Color? = nil
    ) {
        self.init(
            initialReference: reference,
            selectedVerses: selectedVerses,
            verseSelectionStyle: verseSelectionStyle,
            onVerseTap: onVerseTap,
            showsFullChapter: showsFullChapter,
            onNoteIndicatorTap: onNoteIndicatorTap,
            onCollectibleTap: onCollectibleTap,
            onReferenceChange: onReferenceChange,
            onChapterComplete: onChapterComplete,
            audioActiveReference: audioActiveReference,
            audioActiveIndicatorColor: audioActiveIndicatorColor,
            readerNavigation: nil
        )
    }

    private init(initialReference: BibleReference?,
                 selectedVerses: Binding<Set<BibleReference>>? = nil,
                 verseSelectionStyle: VerseSelectionStyle,
                 onVerseTap: ((BibleReference) -> VerseTapResponse)?,
                 showsFullChapter: Bool,
                 onNoteIndicatorTap: ((BibleReference) -> Void)? = nil,
                 onCollectibleTap: ((String) -> Void)? = nil,
                 onReferenceChange: ((BibleReference) -> Void)? = nil,
                 onChapterComplete: ((BibleReference) -> Void)? = nil,
                 audioActiveReference: BibleReference? = nil,
                 audioActiveIndicatorColor: Color? = nil,
                 readerNavigation: BibleReaderNavigation?
    ) {
        assert(
            onVerseTap != nil || YouVersionPlatformConfiguration.isSignInEnabled,
            "onVerseTap must be provided OR YouVersion sign-in must be enabled"
        )
        self.initialReference = initialReference
        self.externalSelectedVerses = selectedVerses
        self.readerNavigation = readerNavigation
        self.showsFullChapter = showsFullChapter
        self.verseSelectionStyle = verseSelectionStyle
        self.onVerseTap = onVerseTap
        self.onNoteIndicatorTap = onNoteIndicatorTap
        self.onCollectibleTap = onCollectibleTap
        self.onReferenceChange = onReferenceChange
        self.onChapterComplete = onChapterComplete
        self.audioActiveReference = audioActiveReference
        self.audioActiveIndicatorColor = audioActiveIndicatorColor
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
                selectedVerses: Binding<Set<BibleReference>>? = nil,
                verseSelectionStyle: VerseSelectionStyle = .solid,
                onVerseTap: ((BibleReference) -> VerseTapResponse)? = nil
    ) {
        YouVersionPlatformConfiguration.configureSignIn(appName: appName, signInPromptMessage: signInMessage)
        self.init(
            initialReference: reference,
            selectedVerses: selectedVerses,
            verseSelectionStyle: verseSelectionStyle,
            onVerseTap: onVerseTap,
            showsFullChapter: false,
            readerNavigation: nil
        )
    }

    public var body: some View {
        Group {
            if let viewModel {
                // swiftlint:disable:next redundant_discardable_let
                let _ = useLatestCallbacks(in: viewModel)
                ReaderContent(
                    viewModel: viewModel,
                    externalSelectedVerses: externalSelectedVerses,
                    audioActiveReference: audioActiveReference,
                    readerNavigation: readerNavigation,
                    chapterHeader: chapterHeaderBuilder,
                    isSearchHidden: isSearchHidden,
                    onReadingStatusChange: readingStatusHandler
                )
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
                        audioActiveIndicatorColor: audioActiveIndicatorColor,
                        onVerseTap: onVerseTap,
                        onNoteIndicatorTap: onNoteIndicatorTap,
                        onCollectibleTap: onCollectibleTap,
                        onReferenceChange: onReferenceChange,
                        onChapterComplete: onChapterComplete
                    )
                } else {
                    BibleReaderViewModel(
                        verseSelectionStyle: verseSelectionStyle,
                        audioActiveIndicatorColor: audioActiveIndicatorColor,
                        onVerseTap: onVerseTap,
                        onNoteIndicatorTap: onNoteIndicatorTap,
                        onCollectibleTap: onCollectibleTap,
                        onReferenceChange: onReferenceChange,
                        onChapterComplete: onChapterComplete
                    )
                }
            }
        }
    }

    private func useLatestCallbacks(in viewModel: BibleReaderViewModel) {
        viewModel.onVerseTap = onVerseTap
        viewModel.onNoteIndicatorTap = onNoteIndicatorTap
        viewModel.onCollectibleTap = onCollectibleTap
        viewModel.onReferenceChange = onReferenceChange
        viewModel.onChapterComplete = onChapterComplete
    }
}

private struct ReaderContent: View {
    @Bindable var viewModel: BibleReaderViewModel
    let externalSelectedVerses: Binding<Set<BibleReference>>?
    let audioActiveReference: BibleReference?
    let readerNavigation: BibleReaderNavigation?
    let chapterHeader: ((BibleChapterDescriptor) -> AnyView)?
    let isSearchHidden: Bool
    let onReadingStatusChange: ((ChapterReadingStatus) -> Void)?
#if !os(tvOS)
    @State private var contextProvider = ContextProvider()
#endif

    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase

    private let fontSettingsDetent = PresentationDetent.height(360)
    private let fontListDetent = PresentationDetent.height(480)
    @State private var selectedDetent = PresentationDetent.height(360)
    @State private var detents: Set<PresentationDetent> = [.height(360), .height(480)]
    @State private var verseScrollCoordinator: VerseScrollCoordinator
    @State private var verseAnchors: [Int] = []
    @State private var lastScrolledVerse: Int?

    init(
        viewModel: BibleReaderViewModel,
        externalSelectedVerses: Binding<Set<BibleReference>>?,
        audioActiveReference: BibleReference?,
        readerNavigation: BibleReaderNavigation?,
        chapterHeader: ((BibleChapterDescriptor) -> AnyView)?,
        isSearchHidden: Bool,
        onReadingStatusChange: ((ChapterReadingStatus) -> Void)?
    ) {
        self.viewModel = viewModel
        self.externalSelectedVerses = externalSelectedVerses
        self.audioActiveReference = audioActiveReference
        self.readerNavigation = readerNavigation
        self.chapterHeader = chapterHeader
        self.isSearchHidden = isSearchHidden
        self.onReadingStatusChange = onReadingStatusChange
        self._verseScrollCoordinator = State(initialValue: VerseScrollCoordinator(viewModel: viewModel))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Spacer()
                .frame(height: 4)
            Divider()
                .frame(height: 1)
            ZStack {
                VStack {
                    mainScroller
                    Spacer(minLength: 0)
                }
                BibleReaderNavButtons()
                    .opacity(viewModel.showingVerseActionsDrawer ? 0 : 1)
                if viewModel.showingVerseActionsDrawer {
                    verseActionDrawer
                        .frame(maxWidth: viewModel.readerMaxWidth, maxHeight: .infinity, alignment: .bottom)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                }
            }
        }
        .foregroundStyle(viewModel.readerTextPrimaryColor)
        .background(viewModel.readerCanvasPrimaryColor)
        .alert(
            String.localized("signOut.question"),
            isPresented: $viewModel.showSignOutConfirmation
        ) {
            Button(String.localized("button.signOut"), role: .destructive) { viewModel.confirmSignOut() }
            Button(String.localized("generic.cancel"), role: .cancel) { }
        } message: {
            Text(String.localized("signOut.explanation"))
        }
        .alert(
            String.localized("signOut.pendinghighlights.question"),
            isPresented: $viewModel.showSignOutWithPendingHighlightsConfirmation
        ) {
            Button(String.localized("signOut.pendinghighlights.confirm"), role: .destructive) { viewModel.confirmPendingHighlightsSignOut() }
            Button(String.localized("generic.cancel"), role: .cancel) { }
        } message: {
            Text(String.localized("signOut.pendinghighlights.explanation"))
        }
        .alert(
            String.localized("dataExchange.highlights.question"),
            isPresented: $viewModel.showingDataExchangeConfirmation
        ) {
            Button(String.localized("generic.cancel"), role: .cancel) { viewModel.cancelDataExchangePrompt() }
            Button(String.localized("dataExchange.continue")) { viewModel.confirmDataExchangePrompt() }
        } message: {
            Text(String.localized("dataExchange.highlights.explanation"))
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
        .sheet(isPresented: $viewModel.showingSignInSheet) {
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
        .onChange(of: viewModel.selectedVerses) { _, newValue in
            externalSelectedVerses?.wrappedValue = newValue
        }
        .onChange(of: externalSelectedVerses?.wrappedValue) { _, newValue in
            if let newValue, newValue != viewModel.selectedVerses {
                viewModel.selectedVerses = newValue
            }
        }
        .onChange(of: reduceMotion, initial: true) { _, newValue in
            viewModel.isReduceMotionEnabled = newValue
        }
        .onChange(of: viewModel.reference) { _, newReference in
            viewModel.resetChapterCompleteTracking()
            viewModel.onReferenceChange?(newReference)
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
            viewModel.isReaderVisible = true
            if let readerNavigation {
                viewModel.handleNavigationRequest(from: readerNavigation)
            }
        }
        .onDisappear {
            viewModel.isReaderVisible = false
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            viewModel.isAppActive = phase == .active
        }
        .onChange(of: viewModel.readingStatus, initial: true) { _, status in
            onReadingStatusChange?(status)
        }
        .environment(viewModel)
        .environment(\.colorScheme, viewModel.colorTheme?.colorScheme ?? .dark)
    }

    // MARK: - Helper views
    private var header: some View {
        HStack {
            if viewModel.version != nil {
                BibleReaderHeaderView(
                    showChrome: true,
                    isSearchHidden: isSearchHidden,
                    onSelectionChange: { version, book, chapter, passageId in
                        Task {
                            let reference = BibleReference(versionId: version, bookId: book, chapter: chapter ?? 1)
                            await viewModel.onHeaderSelectionChange(reference, showIntro: chapter == nil)
                        }
                    },
                    onCompactTap: {
                        viewModel.showChrome = true
                    }
                )
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 8)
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
        BibleReaderDrawer()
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
                        Text(String.localized("reader.learnMore"))
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundStyle(viewModel.readerTextPrimaryColor)
                    }
                }
            }
        }
    }

    private var progressView: some View {
        ProgressView()
            .tint(viewModel.readerTextMutedColor)
            .padding(.vertical, 48)
    }

    /// Describes the currently displayed chapter for the host's chapter header.
    /// The chapter label comes from the version's chapter metadata (which may be
    /// non-numeric), falling back to the numeric index when metadata is missing.
    private var chapterDescriptor: BibleChapterDescriptor {
        let reference = viewModel.reference
        // Match the chapter's metadata by identity rather than array position —
        // a version's chapter list may be sparse or ordered differently from the
        // numeric reference (same matching as BibleReference.existsIn(version:)).
        let chapterMetadata = viewModel.version?.book(with: reference.bookId)?.chapters?.first {
            $0.passageId == reference.chapterPassageId
                || $0.id == reference.chapterPassageId
                || $0.id == String(reference.chapter)
        }
        return BibleChapterDescriptor(
            reference: reference,
            bookName: viewModel.version?.bookName(reference.bookId) ?? reference.bookId,
            chapterLabel: chapterMetadata?.title ?? String(reference.chapter)
        )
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
                                    viewModel.handleVerseTap(reference: reference, actionType: actionType, footnotes: footnotes)
                                },
                                onCollectibleTap: { id in
                                    viewModel.onCollectibleTap?(id)
                                },
                                onAnchorsChanged: { anchors in
                                    verseAnchors = anchors
                                },
                                audioActiveVerse: audioActiveReference?.verseStart,
                                focusedReference: viewModel.focusedReference
                            )
                        }
                        VStack(alignment: .center) {
                            bibleCopyrightBlock
                                .frame(maxWidth: viewModel.readerMaxWidth)
                        }
                    }
                    .frame(maxWidth: viewModel.readerMaxWidth)
                    .padding(.vertical)
                    .padding(.horizontal, 30)
                    .id("topOfContent")
                    // Hide the content until the verse scroll lands
                    // to avoid flashing.
                    .opacity(verseScrollCoordinator.isScrollPending ? 0 : 1)
                    .overlay(alignment: .top) {
                        if verseScrollCoordinator.isScrollPending {
                            progressView
                        }
                    }
                    .onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .named("scrollView"))
                    } action: { newFrame in
                        viewModel.handleScroll(offset: newFrame.minY, contentHeight: newFrame.height)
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
            .coordinateSpace(.named("scrollView"))
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { viewModel.scrollViewHeight = geo.size.height }
                        .onChange(of: geo.size.height) { _, newHeight in
                            viewModel.scrollViewHeight = newHeight
                        }
                }
            )
            .onPreferenceChange(VerseAnchorsPreferenceKey.self) { verseAnchors = $0 }
            .onPreferenceChange(ChapterVerseWordCountKey.self) { viewModel.chapterVerseWordCount = $0 }
            .onChange(of: viewModel.reference) {
                verseAnchors = []
                lastScrolledVerse = nil
            }
            .onChange(of: audioActiveReference) { _, _ in
                applyAudioScrollIfNeeded(scrollProxy: scrollProxy)
            }
            .onChange(of: verseAnchors) { _, _ in
                applyAudioScrollIfNeeded(scrollProxy: scrollProxy)
            }
            .onPreferenceChange(ChapterScrollAnchorsKey.self) { anchors in
                verseScrollCoordinator.handleAnchors(anchors, proxy: scrollProxy)
            }
            .onChange(of: viewModel.scrollAction, initial: true) { _, action in
                switch action {
                case .top:
                    scrollProxy.scrollTo("topOfContent", anchor: .top)
                    lastScrolledVerse = nil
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
                    verseScrollCoordinator.handleScrollTarget(proxy: scrollProxy)
                case .none:
                    break
                }
            }
        }
    }

    private func applyAudioScrollIfNeeded(scrollProxy: ScrollViewProxy) {
        guard let audioRef = audioActiveReference,
              let verse = audioRef.verseStart,
              audioRef.chapter == viewModel.reference.chapter,
              audioRef.bookUSFM.uppercased() == viewModel.reference.bookUSFM.uppercased(),
              !viewModel.isChangingChapter else {
            return
        }
        guard let anchorVerse = verseAnchors.last(where: { $0 <= verse }) else {
            return
        }
        guard anchorVerse != lastScrolledVerse else {
            return
        }
        lastScrolledVerse = anchorVerse
        viewModel.onProgrammaticScroll()
        let anchorId = "ch\(viewModel.reference.chapter)v\(anchorVerse)"
        Task { @MainActor in
            let animation: Animation? = reduceMotion ? nil : .easeInOut(duration: 0.3)
            withAnimation(animation) {
                scrollProxy.scrollTo(anchorId, anchor: .center)
            }
        }
    }

#if !os(tvOS)
    class ContextProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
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

}

#Preview {
    BibleReaderView(
        reference: BibleReference(versionId: 3034, bookId: "PSA", chapter: 117)
    )
    .environment(BibleReaderViewModel.preview)
}
