import SwiftUI
import YouVersionPlatformCore

public struct VotdView: View {
    @State private var reference: BibleReference?
    @State private var title: String?
    @State private var version: BibleVersion?
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .caption2) private var copyrightFontSize = 10

    @State private var bibleVersionId: Int

    public init(bibleVersionId: Int = 3034) {
        self.bibleVersionId = bibleVersionId
    }

    public var body: some View {
        Group {
            if reference != nil {
                textStack
                    .padding()
                    .foregroundStyle(Color.primary)
            } else {
                ProgressView()
            }
        }
        .task {
            guard reference == nil else {
                return
            }

            do {
                let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date())!
                let votdData = try await YouVersionAPI.VOTD.verseOfTheDay(dayOfYear: dayOfYear)
                if let version = try? await BibleVersionRepository.shared.version(withId: bibleVersionId),
                   let reference = version.reference(with: votdData.passageId) {
                    self.reference = reference
                    self.title = version.displayTitle(for: reference, includesVersionAbbreviation: true)
                    self.version = version
                } else {
                    YouVersionPlatformLogger.error(
                        "VotdView: could not load version, or reference is invalid for this version",
                        category: "VOTD"
                    )
                }
            } catch {
                YouVersionPlatformLogger.error("VotdView: error loading votd: \(error)", category: "VOTD")
            }
        }
    }

    private var mutedColor: Color {
        colorScheme == .light ? Color(hex: "#636161") : Color(hex: "#bfbdbd")
    }

    private var textStack: some View {
        VStack(alignment: .leading) {
            HStack(alignment: .top) {
                Image("votd", bundle: .YouVersionUIBundle)
                    .renderingMode(.template)  // to be right in dark mode
                    .resizable()
                    .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(String.localized("verseOfTheDay"))
                        .font(Font.system(size: 12).bold().smallCaps())
                        .foregroundStyle(mutedColor)
                    if let title {
                        Text(title)
                            .font(Font.system(size: 16).bold())
                            .lineLimit(1)
                            .padding(.bottom, 16)
                    } else {
                        ProgressView()
                    }
                }
            }
            if let reference {
                let textOptions = BibleTextOptions(
                    fontSize: 24,
                    wordsOfChristColor: colorScheme.readerTheme.wordsOfChristColor,
                    renderHeadlines: false,
                    renderVerseNumbers: false
                )
                BibleTextView(reference, textOptions: textOptions)
                    .minimumScaleFactor(0.5)
#if !os(tvOS)
                    .textSelection(.enabled)
#endif
                    .padding(.bottom, 16)
            } else {
                ProgressView()
            }
            if let version, let attributionText = version.attributionText {
                Text(attributionText)
                    .font(Font.system(size: copyrightFontSize, weight: .semibold))
                    .foregroundStyle(mutedColor)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.layoutDirection, version.isRightToLeft ? .rightToLeft : .leftToRight)
            }
        }
    }
}

#Preview {
    VotdView(bibleVersionId: 3034)
}
