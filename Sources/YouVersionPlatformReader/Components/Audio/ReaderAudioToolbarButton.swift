import SwiftUI
import YouVersionPlatformUI

/// Starts the configured presentation or restores its controls without restarting playback.
struct ReaderAudioToolbarButton: View {
    @Environment(ReaderAudioViewModel.self) private var audio
    @Environment(BibleReaderViewModel.self) private var reader
    @Environment(\.readerAudioDrawerUXEnabled) private var usesAudioDrawer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isEnabled = audio.isAvailable(for: reader.audioReference)
        let showsProgress = usesAudioDrawer && audio.readerChrome.hasOpenedAudio
        Button {
            guard audio.isAvailable(for: reader.audioReference) else {
                return
            }
            if usesAudioDrawer && audio.readerChrome.showsDrawer {
                audio.toggleDrawer()
            } else if usesAudioDrawer {
                audio.openDrawer()
            } else {
                audio.openLyrics()
            }
        } label: {
            ZStack {
                if showsProgress {
                    Circle()
                        .strokeBorder(reader.readerTextMutedColor.opacity(0.25), lineWidth: 2)
                    Circle()
                        .trim(from: 0, to: audio.progress)
                        .stroke(style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .padding(1)
                        .rotationEffect(.degrees(-90))
                }
                if showsProgress && audio.isPlaying {
                    if reduceMotion {
                        levels(at: 0)
                    } else {
                        TimelineView(.animation(minimumInterval: 1 / 15)) { context in
                            levels(at: context.date.timeIntervalSinceReferenceDate)
                        }
                    }
                } else {
                    Image(systemName: "play.fill")
                        .font(.body.weight(.semibold))
                }
            }
            .readerIconButton()
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
        .accessibilityLabel(String.localized(showsProgress ? drawerActionKey : "audio.play"))
        .accessibilityValue(Text(verbatim: accessibilityValue(isEnabled: isEnabled, showsProgress: showsProgress)))
        .accessibilityActions {
            if showsProgress && isEnabled {
                Button(String.localized(audio.isPlaying ? "audio.pause" : "audio.play"), action: audio.togglePlayback)
            }
        }
        .accessibilityIdentifier(usesAudioDrawer ? "readerAudioOpenDrawer" : "readerAudioOpenLyrics")
    }

    private func accessibilityValue(isEnabled: Bool, showsProgress: Bool) -> String {
        guard isEnabled else {
            return String.localized("loading")
        }
        return showsProgress ? audio.progress.formatted(.percent.precision(.fractionLength(0))) : ""
    }

    private var drawerActionKey: String {
        audio.readerChrome.showsDrawer ? "audio.collapseControls" : "audio.expandControls"
    }

    private func levels(at time: TimeInterval) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<3) { index in
                Capsule()
                    .frame(width: 3, height: 12 + 6 * sin(time * 8 + Double(index) * 2))
            }
        }
    }
}
