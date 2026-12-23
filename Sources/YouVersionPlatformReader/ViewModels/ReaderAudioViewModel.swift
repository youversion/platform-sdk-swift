import Foundation
import Observation
import YouVersionPlatformCore
import YouVersionPlatformUI

/// Playback state and commands used by the Reader.
@MainActor
protocol ReaderAudioPlaying: AnyObject {
    var activeOwnerID: UUID? { get }
    var completedOwnerID: UUID? { get }
    var isPlaybackRequested: Bool { get }
    var position: TimeInterval? { get }

    func play(clip: BibleAudioClip, ownerID: UUID, at position: TimeInterval?, rate: Float)
    func pause(ownerID: UUID)
    func stop(ownerID: UUID)
    func seek(clip: BibleAudioClip, ownerID: UUID, to position: TimeInterval)
    func setRate(_ rate: Float, ownerID: UUID)
}

extension BibleAudioPlayback: ReaderAudioPlaying {}

/// Owns Reader presentation and narrator selection while sharing the transport with BibleCard.
@MainActor
@Observable
final class ReaderAudioViewModel {
    struct LoadRequest: Equatable {
        let reference: BibleReference?
        let verseNumbers: Set<Int>
        var isWaitingForVersion = false
    }

    /// Retains the last confirmed result while the replacement recording loads.
    private(set) var showsPlayButton = false
    private(set) var loadedReference: BibleReference?
    private(set) var recordings: [BibleAudioRecording.Passage] = []
    private(set) var recording: BibleAudioRecording.Passage?
    private(set) var seekCount = 0
    private(set) var showsLyrics = false
    private(set) var showsDrawer = false
    private(set) var hasOpenedAudio = false
    private var readerChromeBeforeLyrics = (showsDrawer: false, hasOpenedAudio: false)
    private(set) var rate: Float = 1

    static let sleepTimerOptions = [5, 10, 15, 30, 60, 120].map { Duration.seconds($0 * 60) }

    private static let preferredRecordingKey = "bible-reader-view--audio-bible-stable-id"
    private let userDefaults: UserDefaults
    @ObservationIgnored private let ownerID = UUID()
    @ObservationIgnored private let playback: any ReaderAudioPlaying
    private var chapterTransition: ChapterTransition?
    @ObservationIgnored private var preferredRecordingID: String?
    @ObservationIgnored private var catalog: BibleAudioSource.Catalog?
    @ObservationIgnored private let sleepTimer: ReaderAudioSleepTimer
    private var idlePosition: TimeInterval?

    /// Shares playback and remembers explicit narrator choices across Reader sessions.
    init(
        playback: any ReaderAudioPlaying = BibleAudioPlayback.shared,
        sleepTimer: ReaderAudioSleepTimer = ReaderAudioSleepTimer(),
        userDefaults: UserDefaults = .standard
    ) {
        self.userDefaults = userDefaults
        self.playback = playback
        self.sleepTimer = sleepTimer
    }

    var isPlaying: Bool {
        playback.activeOwnerID == ownerID && playback.isPlaybackRequested
    }

    var isChangingChapter: Bool { chapterTransition != nil }

    var completedChapter: BibleReference? {
        guard playback.completedOwnerID == ownerID && loadedReference?.verseStart == nil else {
            return nil
        }
        return loadedReference
    }

    /// The Reader stays in its current layout while Lyrics slides over it.
    var readerChrome: (showsDrawer: Bool, hasOpenedAudio: Bool) {
        showsLyrics ? readerChromeBeforeLyrics : (showsDrawer, hasOpenedAudio)
    }

    var sleepTimerDuration: Duration? { sleepTimer.duration }

    var position: TimeInterval {
        if playback.activeOwnerID == ownerID, let position = playback.position {
            return position
        }
        return idlePosition ?? recording?.clip.startSeconds ?? 0
    }

    var progress: Double {
        guard let clip = recording?.clip, clip.duration > 0 else {
            return 0
        }
        return min(1, max(0, (position - clip.startSeconds) / clip.duration))
    }

    var displayedVerse: BibleAudioRecording.Verse? {
        recording?.displayedVerse(at: position)
    }

    /// Indicates whether the visible reference has a playable recording.
    func isAvailable(for reference: BibleReference?) -> Bool {
        reference != nil && loadedReference == reference && recording != nil
    }

    /// Loads audio for the visible text, requiring verse timings for ranges.
    func update(
        for request: LoadRequest, selection: YouVersionAudioBibleSelection? = nil,
        provider: BibleAudioSource.Provider = .live()
    ) async {
        guard !Task.isCancelled else {
            return
        }
        let reference = request.reference
        let currentRecordingID = selection != nil && loadedReference?.versionId == reference?.versionId ? recording?.id : nil
        if chapterTransition?.reference != reference {
            chapterTransition = nil
        }
        playback.stop(ownerID: ownerID)
        loadedReference = nil
        recordings = []
        recording = nil
        idlePosition = nil

        if chapterTransition == nil {
            close()
        }

        guard let reference else {
            if !request.isWaitingForVersion {
                showsPlayButton = false
            }
            close()
            return
        }

        let requestedVerses: Set<Int>
        if let first = reference.verseStart {
            let last = reference.verseEnd ?? first
            requestedVerses = request.verseNumbers.filter { $0 >= first && $0 <= last }
            guard requestedVerses.contains(first) && requestedVerses.contains(last) else {
                showsPlayButton = false
                close()
                return
            }
        } else {
            requestedVerses = request.verseNumbers
        }

        do {
            let catalog: BibleAudioSource.Catalog
            if let existing = self.catalog, existing.versionID == reference.versionId {
                catalog = existing
            } else {
                catalog = try await provider.loadCatalog(reference.versionId)
                try Task.checkCancellation()
                self.catalog = catalog
                preferredRecordingID = userDefaults.string(forKey: Self.preferredRecordingKey).flatMap { stableID in
                    catalog.recordings.first { $0.stableID == stableID }?.id
                }
            }
            let sources = try await BibleAudioSource.recordings(
                for: reference,
                catalog: catalog,
                selection: selection,
                provider: provider,
                preferredRecordingID: preferredRecordingID ?? currentRecordingID
            ) { source in
                guard let passage = source.passage(for: reference, verseNumbers: requestedVerses) else {
                    return false
                }
                let shouldPlay = self.chapterTransition?.shouldPlay == true
                self.chapterTransition = nil
                self.loadedReference = reference
                self.recordings = [passage]
                self.recording = passage
                self.showsPlayButton = true
                if shouldPlay {
                    self.play()
                }
                return true
            }

            var seenIDs = Set<String>()
            recordings = sources.compactMap { source in
                guard let passage = source.passage(for: reference, verseNumbers: requestedVerses),
                      seenIDs.insert(passage.id).inserted else {
                    return nil
                }
                return passage
            }
            if recording == nil {
                loadedReference = reference
                showsPlayButton = false
                close()
            }
        } catch {
            if !Task.isCancelled {
                showsPlayButton = false
                close()
            }
        }
    }

    /// Expands the Reader controls, starting playback only on first presentation.
    func openDrawer() {
        guard recording != nil && !showsLyrics && !isChangingChapter else {
            return
        }
        showsDrawer = true
        if !hasOpenedAudio {
            hasOpenedAudio = true
            play()
        }
    }

    /// Opens Lyrics and starts playback from its current position.
    func openLyrics() {
        guard recording != nil && !showsLyrics else {
            return
        }
        readerChromeBeforeLyrics = (showsDrawer, hasOpenedAudio)
        let shouldStartPlayback = !hasOpenedAudio
        hasOpenedAudio = true
        showsLyrics = true
        showsDrawer = true
        if shouldStartPlayback {
            play()
        }
    }

    /// Returns to the reader and keeps playback only when its drawer controls are available.
    func dismissLyrics(keepsPlaying: Bool) {
        guard keepsPlaying else {
            close()
            return
        }
        showsLyrics = false
        showsDrawer = false
    }

    /// Expands or collapses controls without affecting playback.
    func toggleDrawer() {
        showsDrawer.toggle()
    }

    /// Toggles playback without changing the presentation.
    func togglePlayback() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    /// Preserves play intent when Reader navigation selects an adjacent chapter.
    func prepareChapterChange(to reference: BibleReference, shouldPlay: Bool? = nil) {
        chapterTransition = ChapterTransition(reference: reference, shouldPlay: shouldPlay ?? isPlaying)
        playback.stop(ownerID: ownerID)
    }

    /// Changes narrator, keeping the current verse when the new recording has a cue for it.
    func selectRecording(id: String) {
        guard let replacement = recordings.first(where: { $0.id == id }) else {
            return
        }
        preferredRecordingID = id
        if let stableID = catalog?.recordings.first(where: { $0.id == id })?.stableID {
            userDefaults.set(stableID, forKey: Self.preferredRecordingKey)
        }
        guard recording?.id != id else {
            return
        }
        let shouldResume = isPlaying
        let verse = displayedVerse?.textReferences.first?.verseStart
        playback.stop(ownerID: ownerID)
        recording = replacement
        idlePosition = verse.flatMap { number in
            replacement.verses.first { $0.contains(number) }?.startSeconds
        }
        if shouldResume {
            play()
        }
    }

    /// Changes playback speed without opening or closing the drawer.
    func setRate(_ rate: Float) {
        self.rate = rate
        playback.setRate(rate, ownerID: ownerID)
    }

    /// Sets a wall-clock sleep timer for whole chapters. Passing nil turns it off.
    func setSleepTimer(_ duration: Duration?) {
        if let duration, let loadedReference, loadedReference.verseStart == nil {
            sleepTimer.schedule(for: duration) { [weak self] in
                self?.chapterTransition?.shouldPlay = false
                self?.pause()
            }
        } else if duration == nil {
            sleepTimer.cancel()
        }
    }

    /// Seeks to the previous or next timed cue and reports whether a destination was available.
    func moveVerse(isNext: Bool) -> Bool {
        guard let verse = adjacentVerse(isNext: isNext) else {
            return false
        }
        seek(to: verse.startSeconds)
        return true
    }

    /// Returns the adjacent verse in transport order. In a gap this uses the neighboring cue.
    func adjacentVerse(isNext: Bool) -> BibleAudioRecording.Verse? {
        recording?.adjacentVerse(to: position, isNext: isNext)
    }

    /// Sets the absolute time in the asset, clamped to the displayed passage.
    func seek(to seconds: TimeInterval) {
        guard let clip = recording?.clip, seconds.isFinite else {
            return
        }
        let target = min(max(seconds, clip.startSeconds), clip.endSeconds)
        seekCount += 1
        idlePosition = target
        playback.seek(clip: clip, ownerID: ownerID, to: target)
    }

    /// Releases this reader's audio when the host removes it or goes to the background.
    func close() {
        sleepTimer.cancel()
        playback.stop(ownerID: ownerID)
        chapterTransition = nil
        idlePosition = nil
        showsLyrics = false
        showsDrawer = false
        hasOpenedAudio = false
    }

    private func play() {
        guard let clip = recording?.clip else {
            return
        }
        let seconds = position
        let start: TimeInterval? = if seconds >= clip.endSeconds {
            clip.startSeconds
        } else if playback.activeOwnerID == ownerID {
            nil
        } else {
            seconds
        }
        playback.play(clip: clip, ownerID: ownerID, at: start, rate: rate)
    }

    private func pause() {
        idlePosition = position
        playback.pause(ownerID: ownerID)
    }

    private struct ChapterTransition {
        let reference: BibleReference
        var shouldPlay: Bool
    }
}
