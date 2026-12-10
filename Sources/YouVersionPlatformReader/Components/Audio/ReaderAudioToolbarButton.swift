import SwiftUI
import YouVersionPlatformUI

/// Offers playback and, while playing with the Reader drawer enabled, expansion.
struct ReaderAudioToolbarButton: View {
    @Environment(ReaderAudioViewModel.self) private var audio
    @Environment(BibleReaderViewModel.self) private var reader
    let showsDrawerControls: Bool

    var body: some View {
        if audio.isAvailable(for: reader.audioReference) {
            HStack(spacing: 0) {
                if showsDrawerControls {
                    if audio.isPlaying {
                        Button(action: audio.toggleDrawer) {
                            Image(systemName: "chevron.up")
                                .font(.body.weight(.semibold))
                                .readerIconButton()
                        }
                        .accessibilityLabel(String.localizedPendingSync("audio.expandControls"))
                        .accessibilityIdentifier("readerAudioExpand")
                    }
                    Button(action: audio.togglePlayback) {
                        Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                            .font(.body.weight(.semibold))
                            .readerIconButton()
                    }
                    .accessibilityIdentifier("readerAudioCollapsedPlayPause")
                } else {
                    Button(action: audio.openLyrics) {
                        Image(systemName: "play.fill")
                            .font(.body.weight(.semibold))
                            .readerIconButton()
                    }
                    .accessibilityIdentifier("readerAudioOpenLyrics")
                }
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .contain)
            .modifier(ReaderNavigationCapsule())
        }
    }
}
