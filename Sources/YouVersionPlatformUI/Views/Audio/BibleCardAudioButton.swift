import SwiftUI
import YouVersionPlatformCore

struct BibleCardAudioButton: View {
    static let defaultDiameter: CGFloat = 31
    private static let ringWidth: CGFloat = 2

    let reference: BibleReference
    let cardID: UUID
    let scopeID: UUID
    let tint: Color?
    let progressColor: Color?
    let progressTrackColor: Color?
    let showsVersionPicker: Bool
    let diameter: CGFloat
    let cardForeground: Color
    let cardBackground: Color
    let onStarted: (() -> Void)?
    let onStopped: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var availableClip: ResolvedClip?
    @State private var borderedButtonHeight: CGFloat?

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
                let clip = try await BibleCardAudioSource.clip(for: reference)
                try Task.checkCancellation()
                availableClip = clip.map { ResolvedClip(reference: reference, clip: $0) }
            } catch {
                // Keep the button hidden until a future lookup succeeds.
            }
        }
    }

    @ViewBuilder
    private func playbackButton(clip: BibleAudioClip) -> some View {
        let playback = BibleCardAudioViewModel.shared
        let showsPause = playback.activeCardID == cardID && playback.isPlaybackRequested
        let progress = showsPause ? playback.playbackProgress : nil
        let matchesVersionPicker = tint == nil && showsVersionPicker
        let borderScale = diameter / (borderedButtonHeight ?? diameter)
        let glyph = Image(showsPause ? "pause_96" : "play_96", bundle: .YouVersionUIBundle)
            .resizable()
            .scaledToFit()
            .frame(width: 24, height: 24)
            .accessibilityRepresentation {
                Image(systemName: showsPause ? "pause.circle.fill" : "play.circle.fill")
            }
        let button = Button {
            playback.toggle(clip: clip, cardID: cardID, scopeID: scopeID, onStarted: onStarted, onStopped: onStopped)
        } label: {
            if matchesVersionPicker {
                glyph
                    .foregroundStyle(Color.primary)
                    .scaleEffect(1 / borderScale)
            } else {
                glyph
                    .foregroundStyle(cardBackground)
                    .frame(width: diameter, height: diameter)
                    .background(tint ?? cardForeground, in: .circle)
                    .contentShape(.circle)
            }
        }

        Group {
            if matchesVersionPicker {
                button
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.circle)
                    .fixedSize()
                    .onGeometryChange(for: CGFloat.self) { geometry in
                        geometry.size.height
                    } action: { height in
                        if height > 0 {
                            borderedButtonHeight = height
                        }
                    }
                    .scaleEffect(borderScale)
                    .frame(width: diameter, height: diameter)
            } else {
                button.buttonStyle(.plain)
            }
        }
        .overlay {
            if let progress {
                progressRing(progress: progress)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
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

public extension View {
    /// Keeps opt-in BibleCard audio active while cards scroll offscreen and stops it when this screen disappears.
    /// Place this around the screen that owns the cards, outside any scrolling or lazy container.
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
                BibleCardAudioViewModel.shared.stop(scopeID: scopeID)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    BibleCardAudioViewModel.shared.stop(scopeID: scopeID)
                }
            }
    }
}
