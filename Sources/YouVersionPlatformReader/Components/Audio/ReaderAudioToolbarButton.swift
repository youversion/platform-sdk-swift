import SwiftUI
import YouVersionPlatformUI

/// Offers playback and, while playing with the Reader drawer enabled, expansion.
struct ReaderAudioToolbarButton: View {
    @Environment(ReaderAudioViewModel.self) private var audio
    @Environment(BibleReaderViewModel.self) private var reader
    @Environment(\.readerAudioDrawerUXEnabled) private var usesAudioDrawer

    var body: some View {
        let isEnabled = audio.isAvailable(for: reader.audioReference)
        HStack(spacing: 0) {
            if usesAudioDrawer && audio.readerChrome.hasOpenedAudio {
                if audio.isPlaying {
                    Button(action: audio.toggleDrawer) {
                        Image(systemName: "chevron.up")
                            .font(.body.weight(.semibold))
                            .readerIconButton()
                    }
                    .accessibilityLabel(String.localized("audio.expandControls"))
                    .accessibilityIdentifier("readerAudioExpand")
                }
                Button(action: audio.togglePlayback) {
                    Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                        .font(.body.weight(.semibold))
                        .readerIconButton()
                }
                .accessibilityLabel(String.localized(audio.isPlaying ? "audio.pause" : "audio.play"))
                .accessibilityIdentifier("readerAudioCollapsedPlayPause")
            } else {
                Button(action: audio.openLyrics) {
                    Image(systemName: "play.fill")
                        .font(.body.weight(.semibold))
                        .readerIconButton()
                }
                .accessibilityLabel(String.localized("audio.play"))
                .accessibilityIdentifier("readerAudioOpenLyrics")
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .contain)
        .accessibilityValue(isEnabled ? "" : String.localized("loading"))
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.45)
    }
}
