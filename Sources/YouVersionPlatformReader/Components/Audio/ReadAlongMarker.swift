import SwiftUI
import YouVersionPlatformUI

/// Follows timed cues until the reader intentionally scrolls away.
@MainActor
@Observable
final class ReadAlongTracking {
    var viewport = CGRect.zero
    var isScrolling = false {
        didSet {
            if isScrolling && previousSeekCount != nil && !isMarkerVisible {
                isSuspended = true
            }
        }
    }
    @ObservationIgnored private var lastMovement: ContinuousClock.Instant?
    @ObservationIgnored private var previousSeekCount: Int?
    private var isMarkerVisible = false
    private var isSuspended = false

    private func isDecelerating(at instant: ContinuousClock.Instant) -> Bool {
        guard let lastMovement else {
            return false
        }
        return lastMovement.duration(to: instant) < .milliseconds(120)
    }

    /// The viewport survives backgrounding, but a new audio session should follow its first cue.
    func resetSession() {
        isScrolling = false
        lastMovement = nil
        previousSeekCount = nil
        isMarkerVisible = false
        isSuspended = false
    }

    /// On iOS 17, drag completion precedes the final scroll offset updates.
    func endDrag(at instant: ContinuousClock.Instant = .now) {
        isScrolling = false
        lastMovement = previousSeekCount == nil ? nil : instant
    }

    /// Keep the swipe active while consecutive scroll samples are arriving.
    func trackDeceleration(at instant: ContinuousClock.Instant = .now) {
        if lastMovement != nil {
            lastMovement = isDecelerating(at: instant) ? instant : nil
        }
    }

    /// Oversized text blocks cannot fit entirely in the viewport.
    nonisolated static func isVisible(_ marker: CGRect, in viewport: CGRect) -> Bool {
        if marker.height > viewport.height {
            return marker.maxY > viewport.minY && marker.minY < viewport.maxY
        }
        return marker.minY >= viewport.minY - 1 && marker.maxY <= viewport.maxY + 1
    }

    /// Returns true only for a new destination that needs revealing.
    func shouldReveal(isVisible: Bool, changedCue: Bool, seekCount: Int, at instant: ContinuousClock.Instant = .now) -> Bool {
        let didSeek = previousSeekCount.map { $0 != seekCount } ?? false
        previousSeekCount = seekCount
        isMarkerVisible = isVisible
        if didSeek {
            lastMovement = nil
        }
        if didSeek || isVisible {
            isSuspended = false
        } else if isScrolling || isDecelerating(at: instant) {
            isSuspended = true
        }
        return !isVisible && !isSuspended && (didSeek || changedCue)
    }
}

struct ReadAlongViewport: ViewModifier {
    @GestureState private var isDragging = false
    @Environment(\.readerAudioDrawerUXEnabled) private var usesDrawer
    let tracking: ReadAlongTracking

    func body(content: Content) -> some View {
        if usesDrawer {
            let measured = content.onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .global)
            } action: { tracking.viewport = $0 }
            if #available(iOS 18.0, *) {
                measured.onScrollPhaseChange { _, phase in
                    tracking.isScrolling = phase == .interacting || phase == .decelerating
                }
            } else {
                measured.simultaneousGesture(
                    DragGesture().updating($isDragging) { _, state, _ in state = true }
                )
                .onChange(of: isDragging) { _, dragging in
                    if dragging {
                        tracking.isScrolling = true
                    } else {
                        tracking.endDrag()
                    }
                }
            }
        } else {
            content
        }
    }
}

struct ReadAlongMarker: ViewModifier {
    @Environment(\.readerAudioDrawerUXEnabled) private var usesDrawer
    let tracking: ReadAlongTracking
    let scrollProxy: ScrollViewProxy

    func body(content: Content) -> some View {
        if !usesDrawer {
            content
        } else if #available(iOS 18.0, *) {
            content.overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                GeometryReader { proxy in
                    ReadAlongBar(bounds: BibleTextView.verseBounds(in: layouts, proxy: proxy), tracking: tracking, scrollProxy: scrollProxy)
                }
                .allowsHitTesting(false)
            }
        } else {
            content.environment(\.tracksReadAlongBlocks, true)
                .overlayPreferenceValue(ReadAlongBlockKey.self) { blocks in
                    GeometryReader { proxy in
                        let bounds = blocks.mapValues { anchors in
                            anchors.reduce(CGRect.null) { $0.union(proxy[$1]) }
                        }
                        ReadAlongBar(bounds: bounds, tracking: tracking, scrollProxy: scrollProxy)
                    }
                    .allowsHitTesting(false)
                }
        }
    }
}

private struct ReadAlongBar: View {
    @Environment(ReaderAudioViewModel.self) private var audio
    @Environment(BibleReaderViewModel.self) private var reader
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let bounds: [Int: CGRect]
    let tracking: ReadAlongTracking
    let scrollProxy: ScrollViewProxy

    @State private var previousSample: Sample?

    private enum Target { case verse }

    private struct Sample: Equatable {
        let verse: BibleAudioRecording.Verse
        let isVisible: Bool
        let seekCount: Int
        let showsDrawer: Bool
    }

    var body: some View {
        if audio.hasOpenedAudio && audio.isAvailable(for: reader.audioReference), let verse = audio.displayedVerse {
            let frame = bounds.reduce(CGRect.null) { verse.contains($1.key) ? $0.union($1.value) : $0 }
            if !frame.isNull && !tracking.viewport.isEmpty {
                marker(frame: frame, verse: verse)
            }
        }
    }

    private func marker(frame: CGRect, verse: BibleAudioRecording.Verse) -> some View {
        let animation: Animation? = reduceMotion ? nil : .easeInOut(duration: 0.25)
        let viewport = tracking.viewport
        let count = audio.seekCount
        let isExpanded = audio.showsDrawer
        return ZStack(alignment: .topLeading) {
            Capsule()
                .fill(reader.readerTextPrimaryColor)
                .frame(width: 3, height: frame.height)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, -13)
                .offset(y: frame.minY)
                .animation(animation, value: frame)
            Color.clear
                .frame(width: 1, height: frame.height)
                .id(Target.verse)
                .onGeometryChange(for: Sample.self) { proxy in
                    let rect = proxy.frame(in: .global)
                    let isVisible = ReadAlongTracking.isVisible(rect, in: viewport)
                    return Sample(verse: verse, isVisible: isVisible, seekCount: count, showsDrawer: isExpanded)
                } action: { new in
                    let old = previousSample
                    previousSample = new
                    let hasChangedCue = old?.verse != new.verse || old?.showsDrawer != new.showsDrawer
                    if tracking.shouldReveal(isVisible: new.isVisible, changedCue: hasChangedCue, seekCount: new.seekCount) {
                        withAnimation(animation) {
                            scrollProxy.scrollTo(Target.verse, anchor: .top)
                        }
                    }
                }
                .padding(.top, frame.minY)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .environment(\.layoutDirection, reader.version?.isRightToLeft == true ? .rightToLeft : .leftToRight)
        .accessibilityHidden(true)
    }
}
