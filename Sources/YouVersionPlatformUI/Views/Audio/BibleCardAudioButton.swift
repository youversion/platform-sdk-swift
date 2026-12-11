import SwiftUI
import YouVersionPlatformCore

struct BibleCardAudioButton: View {
    private static let ringWidth: CGFloat = 2

    let reference: BibleReference
    let cardID: UUID
    let scopeID: UUID
    let buttonBackgroundColor: Color?
    let buttonForegroundColor: Color?
    let progressColor: Color?
    let progressTrackColor: Color?
    let diameter: CGFloat
    let selectAudioBibles: YouVersionAudioBibleSelection?
    let onStarted: (() -> Void)?
    let onStopped: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    // Keep the button hidden until an audio lookup succeeds.
    @State private var availableClip: ResolvedClip?

    var body: some View {
        ZStack {
            if let availableClip, availableClip.reference == reference {
                playbackButton(clip: availableClip.clip)
                    .accessibilityIdentifier("bibleCardAudioButton")
            }
        }
        .task(id: reference) {
            guard !Task.isCancelled else {
                return
            }
            availableClip = nil
            do {
                let clip = try await BibleAudioSource.clip(for: reference, selection: selectAudioBibles)
                try Task.checkCancellation()
                availableClip = clip.map { ResolvedClip(reference: reference, clip: $0) }
            } catch {}
        }
    }

    private func playbackButton(clip: BibleAudioClip) -> some View {
        let playback = BibleAudioPlayback.shared
        let showsPause = playback.activeOwnerID == cardID && playback.isPlaybackRequested
        let progress = showsPause ? playback.playbackProgress : nil
        return Button {
            playback.toggle(clip: clip, ownerID: cardID, scopeID: scopeID, onStarted: onStarted, onStopped: onStopped)
        } label: {
            AudioPlayPauseGraphic(
                showsPause: showsPause, diameter: diameter,
                backgroundColor: buttonBackgroundColor, foregroundColor: buttonForegroundColor
            )
                .overlay {
                    if let progress {
                        progressRing(progress: progress)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .frame(minWidth: 44, alignment: .trailing)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityValue(Text(verbatim: progress?.formatted(.percent.precision(.fractionLength(0))) ?? ""))
    }

    private func progressRing(progress: Double) -> some View {
        let track = progressTrackColor ?? Color(hex: colorScheme == .dark ? "4F4D4D" : "E0DEDE")
        return ZStack {
            Circle()
                .strokeBorder(track, lineWidth: Self.ringWidth)
            Circle()
                .inset(by: Self.ringWidth / 2)
                .trim(from: 0, to: progress)
                .stroke(progressColor ?? Color(hex: "F23B22"), lineWidth: Self.ringWidth)
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .linear(duration: 0.1), value: progress)
        }
    }

    private struct ResolvedClip {
        let reference: BibleReference
        let clip: BibleAudioClip
    }
}

/// The play and pause artwork shared by BibleCard and the compact Lyrics drawer.
package struct AudioPlayPauseGraphic: View {
    package static let defaultDiameter: CGFloat = 31

    @Environment(\.colorScheme) private var colorScheme
    private let showsPause: Bool
    private let diameter: CGFloat
    private let backgroundColor: Color?
    private let foregroundColor: Color?

    package init(
        showsPause: Bool,
        diameter: CGFloat = Self.defaultDiameter,
        backgroundColor: Color? = nil,
        foregroundColor: Color? = nil
    ) {
        self.showsPause = showsPause
        self.diameter = diameter
        self.backgroundColor = backgroundColor
        self.foregroundColor = foregroundColor
    }

    package var body: some View {
        let background = backgroundColor ?? Color(hex: colorScheme == .dark ? "333335" : "E9E9EB")
        let foreground = foregroundColor ?? (backgroundColor == nil ? .primary : .white)
        Image(showsPause ? "pause_96" : "play_96", bundle: .YouVersionUIBundle)
            .resizable()
            .scaledToFit()
            .frame(width: 24, height: 24)
            .foregroundStyle(foreground)
            .accessibilityRepresentation {
                Image(systemName: showsPause ? "pause.circle.fill" : "play.circle.fill")
            }
            .frame(width: diameter, height: diameter)
            .background(background, in: .circle)
    }
}

public extension View {
    /// Keeps BibleCard audio playing when the card scrolls offscreen.
    ///
    /// By default, a ``BibleCardView`` stops its audio when it disappears.
    /// SwiftUI can remove a card from the view hierarchy as it scrolls offscreen
    /// in a `List` or `LazyVStack`. That can cut playback short while the user
    /// is still on the same screen.
    ///
    /// Apply this modifier once to the screen that owns the cards. In a scrolling
    /// screen, attach it to the `ScrollView` or `List` itself, outside the card
    /// rows. The playing card can then scroll out of view without interrupting
    /// playback. Playback stops when the scoped screen disappears or its scene
    /// enters the background. When SwiftUI recreates a card, it shows Play.
    /// Tapping Play on the new card starts its passage from the beginning.
    ///
    /// Enable playback on each card with `audioPlayback()`.
    ///
    /// ```swift
    /// import SwiftUI
    /// import YouVersionPlatform
    ///
    /// struct PassageFeed: View {
    ///     let references: [BibleReference]
    ///
    ///     var body: some View {
    ///         ScrollView {
    ///             LazyVStack {
    ///                 ForEach(references, id: \.self) { reference in
    ///                     BibleCardView(reference: reference)
    ///                         .audioPlayback()
    ///                 }
    ///             }
    ///         }
    ///         .bibleCardAudioPlaybackScope()
    ///     }
    /// }
    /// ```
    func bibleCardAudioPlaybackScope() -> some View { // swiftlint:disable:this var_over_func
        modifier(BibleCardAudioPlaybackScope())
    }
}

extension EnvironmentValues {
    @Entry var bibleCardAudioScopeID: UUID?
}

private struct BibleCardAudioPlaybackScope: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    @State private var scopeID = UUID()

    func body(content: Content) -> some View {
        content
            .environment(\.bibleCardAudioScopeID, scopeID)
            .onDisappear {
                BibleAudioPlayback.shared.stop(scopeID: scopeID)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    BibleAudioPlayback.shared.stop(scopeID: scopeID)
                }
            }
    }
}
