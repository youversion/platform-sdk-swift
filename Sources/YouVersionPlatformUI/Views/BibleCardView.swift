import SwiftUI
import YouVersionPlatformCore

/// Selects and orders recordings for a Bible passage.
/// Return a subset of the supplied recordings in your preferred order.
public typealias YouVersionAudioBibleSelection = @MainActor (
    _ reference: BibleReference, _ recordings: [YouVersionAudioBible]
) -> [YouVersionAudioBible]

public struct BibleCardView: View {
    private static let maximumContentWidth: CGFloat = 700

    private let initialReference: BibleReference
    @State private var reference: BibleReference
    @State private var version: BibleVersion?
    private let textOptions: BibleTextOptions
    @Environment(\.bibleCardAudioScopeID) private var audioScopeID
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @State private var audioCardID = UUID()
    @State private var headerControlHeight = AudioPlayPauseGraphic.defaultDiameter
    @State private var versionPickerID = UUID()
    private var audioOptions: AudioOptions?
    private var selectAudioBibles: YouVersionAudioBibleSelection?
    @State private var showingCopyrightSheet = false
    private let showVersionPicker: Bool
    private let onVersionChange: ((BibleVersion) -> Void)?

    public init(
        reference: BibleReference,
        fontFamily: String = "STIX Two Text",
        fontSize: CGFloat = 23,
        showVersionPicker: Bool = false,
        onVersionChange: ((BibleVersion) -> Void)? = nil
    ) {
        self.initialReference = reference
        self.reference = reference
        self.version = nil
        self.textOptions = BibleTextOptions(
            fontFamily: fontFamily,
            fontSize: fontSize,
            textColor: Color.primary,
            verseNumberColor: Color.secondary
        )
        self.showVersionPicker = showVersionPicker
        self.onVersionChange = onVersionChange
    }

    /// Enables passage play/pause with optional button colors and playback callbacks.
    /// The icon defaults to white with a custom button background and to the theme’s primary color otherwise.
    /// The progress indicator defaults to YouVersion orange on a theme-aware gray track.
    /// Playback defaults to the playback audio session category when the host app uses the system defaults.
    /// The host can opt out with `YouVersionPlatformConfiguration.automaticallyConfigureAudio(false)`.
    ///
    /// Call this on the card before modifiers that return another view type.
    /// For cards in a scrolling screen, apply ``BibleCardView/bibleCardAudioPlaybackScope()`` to the
    /// enclosing screen so that scrolling this card offscreen keeps its audio playing.
    public func audioPlayback(
        buttonBackgroundColor: Color? = nil,
        buttonForegroundColor: Color? = nil,
        progressColor: Color? = nil,
        progressTrackColor: Color? = nil,
        onPlaybackStarted: (() -> Void)? = nil,
        onPlaybackStopped: (() -> Void)? = nil
    ) -> BibleCardView {
        var card = self
        card.audioOptions = AudioOptions(
            buttonBackgroundColor: buttonBackgroundColor,
            buttonForegroundColor: buttonForegroundColor,
            progressColor: progressColor,
            progressTrackColor: progressTrackColor,
            onStarted: onPlaybackStarted,
            onStopped: onPlaybackStopped
        )
        return card
    }

    /// Sets the recording preferences used when the card looks up audio for its passage.
    ///
    /// The selection receives the passage and all catalog pages for its Bible version
    /// in server order. Keep the recordings you want and return them in playback
    /// preference order. The card skips unavailable recordings and recordings without
    /// valid timings for the full passage. An empty selection hides the playback button.
    ///
    /// Pass `nil` to use the server's ranking. Apply this and ``audioPlayback()``
    /// directly to the card before modifiers that return another view type. The card
    /// applies the selection when it first looks up audio and when the passage changes.
    public func audioBibleSelection(_ selection: YouVersionAudioBibleSelection? = nil) -> BibleCardView {
        var card = self
        card.selectAudioBibles = selection
        return card
    }

    private func update(version: BibleVersion) {
        let updatedReference = reference(forVersionId: version.id)
        self.version = version
        reference = updatedReference
        onVersionChange?(version)
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                headerReference
                Spacer()
                if let audioOptions, !isReferenceUnavailable {
                    BibleCardAudioButton(
                        reference: reference,
                        cardID: audioCardID,
                        scopeID: audioScopeID ?? audioCardID,
                        buttonBackgroundColor: audioOptions.buttonBackgroundColor,
                        buttonForegroundColor: audioOptions.buttonForegroundColor,
                        progressColor: audioOptions.progressColor,
                        progressTrackColor: audioOptions.progressTrackColor,
                        diameter: showVersionPicker ? headerControlHeight : AudioPlayPauseGraphic.defaultDiameter,
                        selectAudioBibles: selectAudioBibles,
                        onStarted: audioOptions.onStarted,
                        onStopped: audioOptions.onStopped
                    )
                }
                if showVersionPicker {
                    BibleVersionPickingButton(initialVersionId: reference.versionId) { version in
                        update(version: version)
                    }
                    .id(versionPickerID)
                    .onGeometryChange(for: CGFloat.self) { geometry in
                        geometry.size.height
                    } action: { height in
                        if height > 0 {
                            headerControlHeight = height
                        }
                    }
                }
            }
            if isReferenceUnavailable {
                unavailableReferenceView
            } else {
                BibleTextView(reference, textOptions: textOptions)
            }
            HStack(alignment: .top) {
                Button {
                    showingCopyrightSheet.toggle()
                } label: {
                    copyrightView
                }
                .buttonStyle(.plain)
                .padding(.trailing, 16)
                Spacer()
                bibleAppLogo
            }
        }
        .padding()
        .background(backgroundColor)
        .foregroundStyle(foregroundColor)
        .frame(maxWidth: Self.maximumContentWidth)
        .task(id: reference.versionId) {
            let versionID = reference.versionId
            guard version?.id != versionID,
                  let loadedVersion = try? await BibleVersionRepository.shared.version(withId: versionID),
                  !Task.isCancelled && reference.versionId == versionID && version?.id != versionID
            else {
                return
            }
            version = loadedVersion
        }
        .onChange(of: initialReference) { _, newReference in
            if reference.versionId != newReference.versionId {
                versionPickerID = UUID()
            }
            if version?.id != newReference.versionId {
                version = nil
            }
            reference = newReference
        }
        .onChange(of: reference) {
            stopAudio()
        }
        .onChange(of: isReferenceUnavailable) { _, isUnavailable in
            if isUnavailable {
                stopAudio()
            }
        }
        .onChange(of: audioOptions != nil) { _, hasAudio in
            if !hasAudio {
                BibleAudioPlayback.shared.stop(ownerID: audioCardID)
            }
        }
        .onDisappear {
            if audioScopeID == nil {
                stopAudio()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background && audioScopeID == nil {
                stopAudio()
            }
        }
        .sheet(isPresented: $showingCopyrightSheet) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(version?.localizedTitle ?? version?.title ?? "")
                        .font(YouVersionFonts.headerMedium)
                        .padding()
                        .frame(maxWidth: .infinity)
                    Text(version?.promotionalContent ?? version?.copyright ?? "")
                        .padding()
                }
                .frame(maxWidth: .infinity)
            }
            .background(backgroundColor.ignoresSafeArea())
            .foregroundStyle(foregroundColor)
            .presentationDragIndicator(.visible)
            .presentationDetents([.large])
        }
    }
    
    private var foregroundColor: Color {
        colorScheme == .dark ? Color(hex: "#ffffff") : Color(hex: "#121212")
    }
    
    private var backgroundColor: Color {
        colorScheme == .dark ? Color(hex: "#121212") : Color(hex: "#ffffff")
    }

    private var isReferenceUnavailable: Bool {
        guard let version else {
            return false
        }
        return !reference.existsIn(version: version)
    }

    private var unavailableReferenceView: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
            Text(String.localized("passageUnavailable"))
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: .infinity, minHeight: 80, alignment: .leading)
    }
    
    @ViewBuilder
    private var headerReference: some View {
        if let version {
            Text(version.displayTitle(for: reference))
                .font(YouVersionFonts.eyebrowSmall.smallCaps())
                .tracking(1.5)
        }
    }
    
    @ViewBuilder
    private var copyrightView: some View {
        if let copyright = version?.copyright ?? version?.promotionalContent {
            Text(copyright)
                .font(Font.system(size: 11))
                .fontWeight(.bold)
                .multilineTextAlignment(.leading)
                .minimumScaleFactor(0.7)
                .lineLimit(4)
        }
    }
    
    private var bibleAppLogo: some View {
        Image("BibleAppLogotype@3x", bundle: .YouVersionUIBundle)
            .resizable()
            .frame(width: 106, height: 24)
    }

    private func stopAudio() {
        if audioOptions != nil {
            BibleAudioPlayback.shared.stop(ownerID: audioCardID)
        }
    }

    private struct AudioOptions {
        let buttonBackgroundColor: Color?
        let buttonForegroundColor: Color?
        let progressColor: Color?
        let progressTrackColor: Color?
        let onStarted: (() -> Void)?
        let onStopped: (() -> Void)?
    }

    private func reference(forVersionId versionId: Int) -> BibleReference {
        if let verseStart = reference.verseStart {
            let verseEnd = reference.verseEnd ?? verseStart
            if verseStart == verseEnd {
                return BibleReference(
                    versionId: versionId,
                    bookId: reference.bookId,
                    chapter: reference.chapter,
                    verse: verseStart
                )
            }

            return BibleReference(
                versionId: versionId,
                bookId: reference.bookId,
                chapter: reference.chapter,
                verseStart: verseStart,
                verseEnd: verseEnd
            )
        }

        return BibleReference(
            versionId: versionId,
            bookId: reference.bookId,
            chapter: reference.chapter
        )
    }
    
}

#Preview {
    VStack(spacing: 16) {
        BibleCardView(
            reference: BibleReference(
                versionId: BibleVersion.preview.id, bookId: "JHN", chapter: 1, verseStart: 1, verseEnd: 1
            )
        )
        .environment(\.colorScheme, .dark)
        
        BibleCardView(
            reference: BibleReference(
                versionId: BibleVersion.preview.id, bookId: "JHN", chapter: 1, verseStart: 2, verseEnd: 2
            )
        )
        .environment(\.colorScheme, .light)
    }
    .frame(maxHeight: 400)
    .padding(.vertical)
    .background(.green)
}
