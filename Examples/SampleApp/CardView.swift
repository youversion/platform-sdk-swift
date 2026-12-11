import SwiftUI
import YouVersionPlatform

struct CardView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                BibleCardView(
                    reference: BibleReference(versionId: 111, bookId: "JHN", chapter: 1, verse: 1),
                    fontSize: 18
                )
                .audioPlayback()

                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: "Anglicised NIV audio")
                        .font(.caption)
                    BibleCardView(
                        reference: BibleReference(versionId: 111, bookId: "JHN", chapter: 1, verse: 1),
                        fontSize: 18,
                        showVersionPicker: true
                    )
                    .audioPlayback()
                    .audioBibleSelection { reference, recordings in
                        guard reference.versionId == 111 else {
                            return recordings
                        }
                        return recordings.filter {
                            !$0.isDramatized && $0.title.localizedCaseInsensitiveContains("Anglicised")
                        }
                    }
                }

                BibleCardView(
                    reference: BibleReference(versionId: 111, bookId: "MAT", chapter: 1, verse: 23),
                    fontSize: 18,
                    showVersionPicker: true
                )
                .audioPlayback()

                BibleCardView(
                    reference: BibleReference(versionId: 111, bookId: "MAT", chapter: 1, verse: 24),
                    fontSize: 18,
                    showVersionPicker: true
                )
                .audioPlayback(
                    buttonBackgroundColor: .teal,
                    buttonForegroundColor: .black,
                    progressColor: Color(hex: "FFC551"),
                    progressTrackColor: .gray
                )

                BibleCardView(
                    reference: BibleReference(versionId: 111, bookId: "GEN", chapter: 1, verseStart: 8, verseEnd: 9),
                    fontSize: 18,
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
