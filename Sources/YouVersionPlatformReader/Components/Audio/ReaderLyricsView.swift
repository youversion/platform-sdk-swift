import SwiftUI
import YouVersionPlatformCore
import YouVersionPlatformUI

/// A focused presentation of the text accompanying the current recording.
struct ReaderLyricsView: View {
    @Environment(\.readerAudioDrawerUXEnabled) private var usesAudioDrawer
    @Environment(ReaderAudioViewModel.self) private var audio
    @Environment(BibleReaderViewModel.self) private var reader
    @State private var resumesScrollingAt = ContinuousClock.now
    let navigation: ReaderAudioDrawer.Navigation
    let showsText: Bool

    var body: some View {
        VStack(spacing: 0) {
            ReaderLyricsTextArea(resumesScrollingAt: $resumesScrollingAt, showsText: showsText)
                .opacity(showsText ? 1 : 0)
                .accessibilityHidden(!showsText)
                .allowsHitTesting(showsText)
                .overlay(alignment: .topLeading) {
                    Button(action: dismissLyrics) {
                        Image(systemName: "chevron.backward")
                            .font(.body.weight(.semibold))
                            .readerIconButton()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String.localized("back"))
                    .accessibilityIdentifier("readerLyricsBack")
                    .padding(.horizontal, 12)
                }
            ReaderAudioDrawer(navigation: navigation, isInLyrics: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(.rect)
        .simultaneousGesture(TapGesture().onEnded {
            resumesScrollingAt = .now + ReaderLyricsScrollTiming.interactionPause
        })
        .background(reader.readerCanvasPrimaryColor.ignoresSafeArea())
        .accessibilityAction(.escape, dismissLyrics)
    }

    private func dismissLyrics() {
        audio.dismissLyrics(keepsPlaying: usesAudioDrawer)
    }
}

private struct ReaderLyricsTextArea: View {
    @Environment(ReaderAudioViewModel.self) private var audio
    @Binding var resumesScrollingAt: ContinuousClock.Instant
    @State private var chapter: (reference: BibleReference, outcome: Result<BibleTextNode?, Error>)?
    let showsText: Bool

    var body: some View {
        let reference = audio.loadedReference
        GeometryReader { geometry in
            if let reference {
                if let chapter, chapter.reference == reference {
                    switch chapter.outcome {
                    case .success(let text?):
                        ReaderLyricsPassage(
                            resumesScrollingAt: $resumesScrollingAt,
                            reference: reference, chapter: text, height: geometry.size.height,
                            verse: audio.displayedVerse, clip: audio.recording?.clip, showsText: showsText
                        )
                    case .failure(YouVersionAPIError.notPermitted):
                        Text(String.localized("versionUnavailableAutoSelectedMessage"))
                            .padding()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    case .success(nil), .failure:
                        Text(String.localized("bibleText.connectionIssue"))
                            .padding()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .task(id: reference) {
            guard let reference else {
                return
            }
            let outcome: Result<BibleTextNode?, Error>
            do {
                outcome = .success(try await BibleVersionRendering.rootNode(from: reference))
            } catch {
                outcome = .failure(error)
            }
            if !Task.isCancelled {
                chapter = (reference, outcome)
            }
        }
    }
}

private struct ReaderLyricsPassage: View {
    @Environment(BibleReaderViewModel.self) private var reader
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title2) private var verseFontSize = 26.0
    @Binding var resumesScrollingAt: ContinuousClock.Instant
    let reference: BibleReference
    let chapter: BibleTextNode
    let height: CGFloat
    let verse: BibleAudioRecording.Verse?
    let clip: BibleAudioClip?
    let showsText: Bool

    private static let backButtonClearance: CGFloat = 48
    private static let bottomClearance: CGFloat = 12

    @ViewBuilder
    var body: some View {
        let minimumSize = max(18, reader.textOptions.fontSize)
        if let verse {
            let maximumSize = max(minimumSize, verseFontSize)
            let sizeStep = (maximumSize - minimumSize) / 4
            let references = verse.textReferences
            ZStack {
                ViewThatFits(in: .vertical) {
                    centeredText(references, fontSize: maximumSize)
                    centeredText(references, fontSize: maximumSize - sizeStep)
                    centeredText(references, fontSize: (maximumSize + minimumSize) / 2)
                    centeredText(references, fontSize: minimumSize + sizeStep)
                    centeredText(references, fontSize: minimumSize)
                    scrollingText(references, fontSize: minimumSize, times: verse.startSeconds...verse.endSeconds)
                }
                .id(references)
                .transition(ReaderLyricsVerseTransition())
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .animation(showsText && !reduceMotion ? ReaderLyricsVerseTransition.animation : nil, value: references)
        } else if let clip {
            scrollingText([reference], fontSize: minimumSize, times: clip.startSeconds...clip.endSeconds)
                .id(reference)
        }
    }

    private func centeredText(_ references: [BibleReference], fontSize: CGFloat) -> some View {
        ReaderLyricsCenterLayout(height: height, top: Self.backButtonClearance, bottom: Self.bottomClearance) {
            text(references, fontSize: fontSize)
        }
    }

    private func scrollingText(_ references: [BibleReference], fontSize: CGFloat, times: ClosedRange<TimeInterval>) -> some View {
        ReaderLyricsScrollView(
            resumesScrollingAt: $resumesScrollingAt, times: times, viewportHeight: max(0, height - Self.backButtonClearance)
        ) {
            text(references, fontSize: fontSize)
        }
        .padding(.top, Self.backButtonClearance)
    }

    private func text(_ references: [BibleReference], fontSize: CGFloat) -> some View {
        let options = reader.textOptions
        return ReaderLyricsText(
            chapter: chapter,
            references: references,
            options: BibleTextOptions(
                fontFamily: options.fontFamily,
                fontSize: fontSize,
                lineSpacing: options.lineSpacing,
                textColor: options.textColor,
                verseNumberColor: options.verseNumberColor,
                wordsOfChristColor: options.wordsOfChristColor,
                renderHeadlines: false
            )
        )
    }
}

/// Reproduces the overlapping verse motion from LyricsAnimationLab.
private struct ReaderLyricsVerseTransition: Transition {
    static let animation = Animation.linear(duration: 0.65)

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .modifier(ReaderLyricsVerseMotion(phase: phase.value))
            .zIndex(phase == .didDisappear ? 1 : 0)
            .accessibilityHidden(phase == .didDisappear)
            .allowsHitTesting(phase != .didDisappear)
    }
}

private struct ReaderLyricsVerseMotion: ViewModifier, Animatable {
    var phase: Double

    private static let overlap = 0.8
    private static let fade = 0.75
    private static let minimumScale = 0.85
    private static let maximumBlur = 8.0
    private static let travel = 64.0

    nonisolated var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    func body(content: Content) -> some View {
        let span = 1 / (2 - Self.overlap)
        let isEntering = phase < 0
        let progress = isEntering ? clamp((1 + phase - (1 - span)) / span) : clamp(phase / span)
        let eased = progress * progress * (3 - 2 * progress)
        let distance = isEntering ? 1 - eased : eased
        let visibility = isEntering ? progress : 1 - progress
        return content
            .scaleEffect(1 - (1 - Self.minimumScale) * distance)
            .blur(radius: Self.maximumBlur * distance)
            .offset(y: (isEntering ? 1 : -1) * Self.travel * distance)
            .opacity(clamp(visibility / Self.fade))
    }

    private func clamp(_ value: Double) -> Double {
        min(1, max(0, value))
    }
}

private struct ReaderLyricsText: View {
    let chapter: BibleTextNode
    let references: [BibleReference]
    let options: BibleTextOptions

    var body: some View {
        VStack(alignment: .leading) {
            ForEach(references, id: \.self) { reference in
                BibleTextView(chapter: chapter, reference: reference, textOptions: options)
            }
        }
        .accessibilityIdentifier("readerLyricsVerse")
        .frame(maxWidth: 620, alignment: .leading)
        .padding(.horizontal, 48)
        .frame(maxWidth: .infinity)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Centers text in the entire area above the drawer, with room for the Back button.
private struct ReaderLyricsCenterLayout: Layout {
    let height: CGFloat
    let top: CGFloat
    let bottom: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews[0].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: size.width, height: max(height, top + size.height + bottom))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let textProposal = ProposedViewSize(width: bounds.width, height: nil)
        let textHeight = subviews[0].sizeThatFits(textProposal).height
        let offset = min(bounds.height - bottom - textHeight, max(top, (bounds.height - textHeight) / 2))
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.minY + offset), anchor: .topLeading, proposal: textProposal)
    }
}

private struct ReaderLyricsScrollView<Content: View>: View {
    @Environment(ReaderAudioViewModel.self) private var audio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var resumesScrollingAt: ContinuousClock.Instant
    @State private var contentHeight: CGFloat = 0
    @State private var isManuallyScrolling = false
    let times: ClosedRange<TimeInterval>
    let viewportHeight: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        scrollView
            .frame(height: viewportHeight)
            .accessibilityIdentifier("readerLyricsScroll")
    }

    private var overflow: CGFloat { max(0, contentHeight - viewportHeight) }
    private var scrollAnimation: Animation? { reduceMotion ? nil : .linear(duration: 0.1) }

    // Keep observing the playback position while a manual hold is active.
    private var scrollFraction: Double? {
        guard audio.isPlaying && !isManuallyScrolling && viewportHeight > 0 && overflow > 0 else {
            return nil
        }
        let position = audio.position
        guard ContinuousClock.now >= resumesScrollingAt else {
            return nil
        }
        return ReaderLyricsScrollTiming.fraction(at: position, during: times)
    }

    @ViewBuilder
    private var scrollView: some View {
        if #available(iOS 18.0, macOS 15.0, tvOS 18.0, *) {
            ScrollView {
                measuredContent
            }
            .modifier(ReaderLyricsScrollOffset(offset: scrollFraction.map { $0 * overflow }, animation: scrollAnimation))
            .onScrollPhaseChange { _, newPhase in
                let wasManuallyScrolling = isManuallyScrolling
                isManuallyScrolling = newPhase == .tracking || newPhase == .interacting || newPhase == .decelerating
                if isManuallyScrolling || wasManuallyScrolling {
                    suspendAutoScroll()
                }
            }
        } else {
#if os(iOS)
            let steps = 100
            ScrollViewReader { proxy in
                ScrollView {
                    measuredContent.overlay(alignment: .topLeading) {
                        if overflow > 0 {
                            VStack(spacing: overflow / CGFloat(steps)) {
                                ForEach(0...steps, id: \.self) { step in
                                    Color.clear.frame(width: 1, height: 0).id(step)
                                }
                            }
                            .accessibilityHidden(true)
                            .allowsHitTesting(false)
                        }
                    }
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 5)
                        .onChanged { _ in suspendAutoScroll() }
                        .onEnded { _ in suspendAutoScroll() }
                )
                .onChange(of: scrollFraction.map { Int(($0 * Double(steps)).rounded()) }, initial: true) { _, step in
                    if let step {
                        withAnimation(scrollAnimation) {
                            proxy.scrollTo(step, anchor: .top)
                        }
                    }
                }
            }
#endif
        }
    }

    private var measuredContent: some View {
        content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
    }

    private func suspendAutoScroll() {
        resumesScrollingAt = .now + ReaderLyricsScrollTiming.interactionPause
    }
}

@available(iOS 18.0, macOS 15.0, tvOS 18.0, *)
private struct ReaderLyricsScrollOffset: ViewModifier {
    @State private var position = ScrollPosition(edge: .top)
    let offset: CGFloat?
    let animation: Animation?

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onChange(of: offset, initial: true) { _, offset in
                if let offset {
                    withAnimation(animation) {
                        position.scrollTo(y: offset)
                    }
                }
            }
    }
}

enum ReaderLyricsScrollTiming {
    static let interactionPause: Duration = .seconds(15)

    /// Holds the first and last lines in place for up to one second of audio each.
    static func fraction(at position: TimeInterval, during times: ClosedRange<TimeInterval>) -> Double {
        let duration = times.upperBound - times.lowerBound
        guard duration > 0 else {
            return 0
        }
        let hold = min(1, duration / 4)
        let fraction = (position - times.lowerBound - hold) / (duration - 2 * hold)
        return min(max(0, fraction), 1)
    }
}
