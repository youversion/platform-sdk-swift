import SwiftUI
import YouVersionPlatform

struct CardView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                BibleCardView(
                    reference: BibleReference(versionId: 111, bookId: "JHN", chapter: 1, verse: 1),
                    fontSize: 14
                )
                .audioPlayback()

                BibleCardView(
                    reference: BibleReference(versionId: 111, bookId: "MAT", chapter: 1, verse: 23),
                    fontSize: 14,
                    showVersionPicker: true
                )
                .audioPlayback(buttonBackground: .teal)

                BibleCardView(
                    reference: BibleReference(versionId: 111, bookId: "MAT", chapter: 1, verse: 24),
                    fontSize: 14,
                    showVersionPicker: true
                )
                .audioPlayback(
                    buttonBackground: .teal,
                    buttonForeground: .black,
                    progressColor: Color(hex: "FFC551"),
                    progressTrackColor: .gray
                )

                BibleCardView(
                    reference: BibleReference(versionId: 111, bookId: "GEN", chapter: 1, verseStart: 8, verseEnd: 9),
                    fontSize: 14,
                    showVersionPicker: true
                )
                .audioPlayback()
            }
            .padding(16)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .bibleCardAudioPlaybackScope()
    }
}

#Preview {
    CardView()
}
