import Observation
import SwiftUI
import YouVersionPlatformCore
import YouVersionPlatformUI

/// Scrolls the reader to a requested verse. SwiftUI exposes no "chapter laid out" signal,
/// so the scroll fires when either input arrives — the scroll target, or the chapter's
/// ``ChapterScrollAnchors`` — since the target can already be on screen (no new anchors) or
/// still loading (target set before anchors).
@MainActor
@Observable
final class VerseScrollCoordinator {
    /// How long a scroll stays pending before it's abandoned, if the chapter never lays out.
    private let fallbackTimeout: Duration = .seconds(2)

    /// True while a verse is requested but not yet scrolled to.
    private(set) var isScrollPending = false

    private let viewModel: BibleReaderViewModel
    private let waitForNextFrame: @MainActor () async -> Void
    private var anchors: ChapterScrollAnchors?
    private(set) var scrollTask: Task<Void, Never>?

    private var scrollTargetReference: BibleReference? {
        viewModel.scrollTarget?.reference
    }

    private var targetBlockID: Int? {
        guard let reference = scrollTargetReference, let verse = reference.verseStart,
              let anchors, anchors.chapter == reference.chapter else {
            return nil
        }
        return anchors.blockFirstVerse(forTargetVerse: verse)
    }

    init(
        viewModel: BibleReaderViewModel,
        waitForNextFrame: @escaping @MainActor () async -> Void = { await DisplayFrame().nextFrame() }
    ) {
        self.viewModel = viewModel
        self.waitForNextFrame = waitForNextFrame
    }

    /// Waits for anchors when a placeholder replaces the chapter, including on a same-chapter reload.
    func handleScrollTarget(scrollTo: @escaping (Int) -> Void) {
        scrollTask?.cancel()
        isScrollPending = true
        if let blockID = targetBlockID {
            scrollToTargetBlock(blockID, scrollTo: scrollTo)
        } else {
            scrollTask = Task { @MainActor [weak self, fallbackTimeout] in
                // swiftlint:disable:next common_debug_statements
                try? await Task.sleep(for: fallbackTimeout)
                guard !Task.isCancelled else {
                    return
                }
                self?.clearScrollState()
            }
        }
    }

    /// Replaces any pending scroll or timeout when the rendered destinations change.
    func handleAnchors(_ newAnchors: ChapterScrollAnchors?, scrollTo: @escaping (Int) -> Void) {
        anchors = newAnchors
        guard isScrollPending else {
            return
        }
        if let newAnchors, newAnchors.chapter != scrollTargetReference?.chapter {
            clearScrollState()
            return
        }
        handleScrollTarget(scrollTo: scrollTo)
    }

    /// Scrolls to the target block on the next display frame — the anchors arrive before
    /// SwiftUI commits the layout, so scrolling in the same tick lands at the chapter top.
    /// The target and pending state are held until the scroll completes so a repeat anchor
    /// fire mid-scroll still resolves. Single-flight: a new scroll cancels any pending one.
    private func scrollToTargetBlock(_ blockID: Int, scrollTo: @escaping (Int) -> Void) {
        scrollTask = Task { @MainActor [weak self, waitForNextFrame] in
            await waitForNextFrame()
            if Task.isCancelled {
                return
            }
            scrollTo(blockID)
            if let target = self?.viewModel.scrollTarget, target.shouldFocus {
                // Focus `target.reference` a frame after the scroll.
                await waitForNextFrame()
                if Task.isCancelled {
                    return
                }
                self?.viewModel.focusReference(target.reference)
            }
            self?.clearScrollState()
        }
    }

    private func clearScrollState() {
        scrollTask?.cancel()
        viewModel.finishChapterChange()
        isScrollPending = false
    }
}

/// Suspends until the next display frame (v-sync), so a scroll runs after SwiftUI has
/// committed the current layout.
@MainActor
private final class DisplayFrame: NSObject {
    private var displayLink: CADisplayLink?
    private var continuation: CheckedContinuation<Void, Never>?

    func nextFrame() async {
        await withCheckedContinuation { continuation in
#if os(macOS)
            continuation.resume()
#else
            self.continuation = continuation
            let displayLink = CADisplayLink(target: self, selector: #selector(fire))
            displayLink.add(to: .main, forMode: .common)
            self.displayLink = displayLink
#endif
        }
    }

    @objc private func fire() {
        displayLink?.invalidate()
        displayLink = nil
        continuation?.resume()
        continuation = nil
    }
}
