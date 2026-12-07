import AVFoundation
import Observation

/// Coordinates the single active Bible audio session.
@MainActor
@Observable
package final class BibleAudioPlayback {
    package static let shared = BibleAudioPlayback()

    package private(set) var activeOwnerID: UUID?
    package private(set) var completedOwnerID: UUID?
    package private(set) var isPlaybackRequested = false
    private(set) var playbackProgress: Double?
    package private(set) var position: TimeInterval?

    @ObservationIgnored private var playbackRate: Float = 1
    @ObservationIgnored private var retainsPositionAtEnd = false
    @ObservationIgnored private var isSeeking = false
    @ObservationIgnored private var hasReachedEnd = false
    @ObservationIgnored private var seekPosition: TimeInterval?

    @ObservationIgnored private var activeScopeID: UUID?
    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private var playTask: Task<Void, Never>?
    @ObservationIgnored private var observations: BibleAudioObservations?
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var isReady = false
    @ObservationIgnored private var onStarted: (() -> Void)?
    @ObservationIgnored private var onStopped: (() -> Void)?

    /// Starts a new clip, pauses active playback, or resumes its clip from the current position.
    func toggle(
        clip: BibleAudioClip,
        ownerID: UUID,
        scopeID: UUID,
        onStarted: (() -> Void)?,
        onStopped: (() -> Void)?
    ) {
        if activeOwnerID == ownerID && isPlaybackRequested {
            pause()
            return
        }

        if activeOwnerID != ownerID {
            endPlayback()
            guard activeOwnerID == nil else {
                return
            }
            activeOwnerID = ownerID
            activeScopeID = scopeID
            self.onStarted = onStarted
            self.onStopped = onStopped
        }

        isPlaybackRequested = true
        schedulePlayback(clip: clip, seekTo: nil)
    }

    /// Starts or resumes Reader audio, optionally at a specific time in the asset.
    package func play(clip: BibleAudioClip, ownerID: UUID, at position: TimeInterval?, rate: Float) {
        if activeOwnerID != ownerID {
            endPlayback()
            guard activeOwnerID == nil else {
                return
            }
            activeOwnerID = ownerID
        }
        retainsPositionAtEnd = true
        playbackRate = rate
        isPlaybackRequested = true
        schedulePlayback(clip: clip, seekTo: position)
    }

    /// Moves playback within the active clip without changing play or pause intent.
    package func seek(clip: BibleAudioClip, ownerID: UUID, to position: TimeInterval) {
        guard activeOwnerID == ownerID else {
            return
        }
        schedulePlayback(clip: clip, seekTo: position)
    }

    /// Pauses the current owner if its audio is active.
    package func pause(ownerID: UUID) {
        if activeOwnerID == ownerID {
            completedOwnerID = nil
            pause()
        }
    }

    /// Changes speed without resuming paused audio.
    package func setRate(_ rate: Float, ownerID: UUID) {
        guard activeOwnerID == ownerID else {
            return
        }
        playbackRate = rate
        player.defaultRate = rate
        if isPlaybackRequested && isReady && !isSeeking && player.timeControlStatus != .paused {
            player.rate = rate
        }
    }

    /// Stops playback for this owner, for example when it changes passage.
    package func stop(ownerID: UUID) {
        if activeOwnerID == ownerID {
            endPlayback()
        }
    }

    /// Stops playback when its host screen is no longer visible or active.
    func stop(scopeID: UUID) {
        if activeScopeID == scopeID {
            endPlayback()
        }
    }

    private func schedulePlayback(clip: BibleAudioClip, seekTo requestedPosition: TimeInterval?) {
        playTask?.cancel()
        let target = requestedPosition.map { min(max($0, clip.startSeconds), clip.endSeconds) } ?? seekPosition
        seekPosition = target
        hasReachedEnd = false
        completedOwnerID = nil
        isSeeking = target != nil || !isReady
        if let target {
            updateProgress(position: target, start: clip.startSeconds, end: clip.endSeconds)
        }
        playTask = Task { [weak self] in
            await self?.preparePlayback(clip: clip, seekTo: target)
        }
    }

    private func preparePlayback(clip: BibleAudioClip, seekTo target: TimeInterval?) async {
        do {
            try Task.checkCancellation()
            if !isReady {
                let asset = AVURLAsset(url: clip.url)
                let duration = try await asset.load(.duration).seconds
                try Task.checkCancellation()
                guard duration.isFinite && clip.endSeconds <= duration else {
                    endPlayback()
                    return
                }

                let item = AVPlayerItem(asset: asset)
                let from = CMTime(seconds: clip.startSeconds, preferredTimescale: 1000)
                let end = CMTime(seconds: clip.endSeconds, preferredTimescale: 1000)
                guard from < end else {
                    endPlayback()
                    return
                }
                item.forwardPlaybackEndTime = end
                player.replaceCurrentItem(with: item)
                observations = BibleAudioObservations(player: player, item: item, end: end) { [weak self, weak item] event in
                    guard let self, let item, player.currentItem === item else {
                        return
                    }
                    switch event {
                    case .playing:
                        if isPlaybackRequested && !hasStarted && player.timeControlStatus == .playing {
                            hasStarted = true
                            updateProgress(position: player.currentTime().seconds, start: from.seconds, end: end.seconds)
                            onStarted?()
                        }
                    case .position:
                        if hasStarted && isPlaybackRequested && !isSeeking {
                            updateProgress(position: player.currentTime().seconds, start: from.seconds, end: end.seconds)
                        }
                    case .paused:
                        if hasStarted && !isSeeking && player.timeControlStatus == .paused {
                            pause()
                        }
                    case .interrupted:
                        pause()
                    case .ended:
                        if !isSeeking && player.currentTime().seconds >= end.seconds - 0.02 {
                            finishClip(clip, didPlayToEnd: true)
                        }
                    case .failed:
                        endPlayback()
                    }
                }
            }

            if let seconds = target ?? (isReady ? nil : clip.startSeconds) {
                let time = CMTime(seconds: seconds, preferredTimescale: 1000)
                let didSeek = await player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
                try Task.checkCancellation()
                guard didSeek else {
                    endPlayback()
                    return
                }
            }

            isReady = true
            isSeeking = false
            seekPosition = nil
            if target == clip.endSeconds {
                finishClip(clip, didPlayToEnd: false)
            } else if isPlaybackRequested {
                player.defaultRate = playbackRate
                player.play()
            }
        } catch {
            if !Task.isCancelled {
                endPlayback()
            }
        }
    }

    private func updateProgress(position: TimeInterval, start: TimeInterval, end: TimeInterval) {
        if position.isFinite {
            self.position = min(max(position, start), end)
            playbackProgress = min(max((position - start) / (end - start), 0), 1)
        }
    }

    private func pause() {
        if !isReady {
            endPlayback()
            return
        }

        isPlaybackRequested = false
        player.pause()
        if hasStarted {
            hasStarted = false
            onStopped?()
        }
    }

    private func finishClip(_ clip: BibleAudioClip, didPlayToEnd: Bool) {
        guard !hasReachedEnd else {
            return
        }
        hasReachedEnd = true
        if retainsPositionAtEnd {
            pause()
            updateProgress(position: clip.endSeconds, start: clip.startSeconds, end: clip.endSeconds)
            if didPlayToEnd {
                completedOwnerID = activeOwnerID
            }
        } else {
            endPlayback()
        }
    }

    private func endPlayback() {
        let didStop = hasStarted ? onStopped : nil
        playTask?.cancel()
        playTask = nil
        observations = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        isPlaybackRequested = false
        isReady = false
        hasStarted = false
        activeOwnerID = nil
        completedOwnerID = nil
        hasReachedEnd = false
        activeScopeID = nil
        playbackProgress = nil
        position = nil
        playbackRate = 1
        retainsPositionAtEnd = false
        isSeeking = false
        seekPosition = nil
        onStarted = nil
        onStopped = nil
        didStop?()
    }
}

private final class BibleAudioObservations {
    enum Event: Sendable {
        case playing
        case position
        case paused
        case interrupted
        case ended
        case failed
    }

    private let player: AVPlayer
    private var transport: NSKeyValueObservation?
    private var itemStatus: NSKeyValueObservation?
    private var notifications: [any NSObjectProtocol] = []
    private var boundary: Any?
    private var position: Any?

    init(player: AVPlayer, item: AVPlayerItem, end: CMTime, receive: @escaping @MainActor @Sendable (Event) -> Void) {
        self.player = player
        transport = player.observe(\.timeControlStatus) { player, _ in
            switch player.timeControlStatus {
            case .playing:
                Task { @MainActor in receive(.playing) }
            case .paused:
                Task { @MainActor in receive(.paused) }
            default:
                break
            }
        }
        itemStatus = item.observe(\.status, options: [.initial]) { item, _ in
            if item.status == .failed {
                Task { @MainActor in receive(.failed) }
            }
        }
        boundary = player.addBoundaryTimeObserver(forTimes: [NSValue(time: end)], queue: nil) {
            Task { @MainActor in receive(.ended) }
        }
        position = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 10), queue: .main) { _ in
            Task { @MainActor in receive(.position) }
        }
        let center = NotificationCenter.default
        notifications = [
            center.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: nil) { _ in
                Task { @MainActor in receive(.ended) }
            },
            center.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: nil) { _ in
                Task { @MainActor in receive(.failed) }
            }
        ]
#if !os(macOS)
        notifications.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil) { notification in
            let type = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if type == AVAudioSession.InterruptionType.began.rawValue {
                Task { @MainActor in receive(.interrupted) }
            }
        })
        notifications.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: nil) { notification in
            let reason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            if reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                Task { @MainActor in receive(.interrupted) }
            }
        })
#endif
    }

    deinit {
        for notification in notifications {
            NotificationCenter.default.removeObserver(notification)
        }
        if let boundary {
            player.removeTimeObserver(boundary)
        }
        if let position {
            player.removeTimeObserver(position)
        }
    }
}
