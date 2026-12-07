import SwiftUI
import YouVersionPlatformUI

/// A focused presentation of a single timed verse or combined verse range.
struct ReaderLyricsView: View {
    @Environment(\.readerAudioDrawerUXEnabled) private var usesAudioDrawer
    @Environment(ReaderAudioViewModel.self) private var audio
    @Environment(BibleReaderViewModel.self) private var reader

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: dismissLyrics) {
                    Image(systemName: "chevron.backward")
                        .font(.body.weight(.semibold))
                        .readerIconButton()
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String.localized("back"))
                .accessibilityIdentifier("readerLyricsBack")
                Spacer()
            }
            .padding(.horizontal, 12)
            ReaderLyricsVerse()
            if audio.showsDrawer {
                ReaderAudioDrawer(navigation: .verses)
            } else {
                ReaderAudioToolbarButton(showsDrawerControls: true)
                    .padding(.bottom, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(reader.readerCanvasPrimaryColor.ignoresSafeArea())
        .accessibilityAction(.escape, dismissLyrics)
    }

    private func dismissLyrics() {
        audio.dismissLyrics(keepsPlaying: usesAudioDrawer)
    }
}

private struct ReaderLyricsVerse: View {
    @Environment(ReaderAudioViewModel.self) private var audio
    @Environment(BibleReaderViewModel.self) private var reader
    @ScaledMetric(relativeTo: .title2) private var verseFontSize = 26.0

    var body: some View {
        ScrollView {
            verseContent
                .frame(maxWidth: 620, alignment: .leading)
                .padding(.horizontal, 48)
                .padding(.top, 36)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity)
        }
        .id(audio.displayedVerse?.textReferences)
        .accessibilityIdentifier("readerLyricsScroll")
    }

    @ViewBuilder
    private var verseContent: some View {
        if let verse = audio.displayedVerse {
            let options = reader.textOptions
            VStack(alignment: .leading) {
                ForEach(verse.textReferences, id: \.self) { reference in
                    BibleTextView(
                        reference,
                        textOptions: BibleTextOptions(
                            fontFamily: options.fontFamily,
                            fontSize: max(options.fontSize, verseFontSize),
                            lineSpacing: options.lineSpacing,
                            textColor: options.textColor,
                            verseNumberColor: options.verseNumberColor,
                            wordsOfChristColor: options.wordsOfChristColor,
                            renderHeadlines: false
                        )
                    )
                }
            }
            .accessibilityIdentifier("readerLyricsVerse")
        }
    }
}
