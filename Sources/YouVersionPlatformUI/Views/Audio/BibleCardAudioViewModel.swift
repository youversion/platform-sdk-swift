import AVFoundation
import Observation

/// Coordinates the single active Card playback session.
@MainActor
@Observable
final class BibleCardAudioViewModel {
    static let shared = BibleCardAudioViewModel()

    private(set) var activeCardID: UUID?
    private(set) var isPlaybackRequested = false
    private(set) var playbackProgress: Double?

    @ObservationIgnored private var activeScopeID: UUID?
    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private var playTask: Task<Void, Never>?
    @ObservationIgnored private var observations: BibleCardAudioObservations?
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var isReady = false
    @ObservationIgnored private var onStarted: (() -> Void)?
    @ObservationIgnored private var onStopped: (() -> Void)?

    /// Starts a new clip, pauses the active card, or resumes its clip from the current position.
    func toggle(
        clip: BibleAudioClip,
        cardID: UUID,
        scopeID: UUID,
        onStarted: (() -> Void)?,
        onStopped: (() -> Void)?
    ) {
        if activeCardID == cardID, isPlaybackRequested {
            pause()
            return
        }

        if activeCardID != cardID {
            endPlayback()
            guard activeCardID == nil else {
                return
            }
            activeCardID = cardID
            activeScopeID = scopeID
            self.onStarted = onStarted
            self.onStopped = onStopped
        }

        isPlaybackRequested = true
        playTask = Task { [weak self] in
            await self?.play(clip: clip)
        }
    }

    /// Stops playback owned by this card, for example when it changes passage.
    func stop(cardID: UUID) {
        if activeCardID == cardID {
            endPlayback()
        }
    }

    /// Stops playback when its host screen is no longer visible or active.
    func stop(scopeID: UUID) {
        if activeScopeID == scopeID {
            endPlayback()
        }
    }

    private func play(clip: BibleAudioClip) async {
        do {
            try Task.checkCancellation()
            if !isReady {
                let asset = AVURLAsset(url: clip.url)
                let duration = try await asset.load(.duration).seconds
                try Task.checkCancellation()
                guard duration.isFinite, clip.endSeconds <= duration else {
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
                observations = BibleCardAudioObservations(player: player, item: item, end: end) { [weak self, weak item] event in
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
                    case .position(let seconds):
                        if hasStarted && isPlaybackRequested {
                            updateProgress(position: seconds, start: from.seconds, end: end.seconds)
                        }
                    case .paused:
                        if hasStarted && player.timeControlStatus == .paused {
                            pause()
                        }
                    case .interrupted:
                        pause()
                    case .ended, .failed:
                        endPlayback()
                    }
                }

                let didSeek = await player.seek(to: from, toleranceBefore: .zero, toleranceAfter: .zero)
                try Task.checkCancellation()
                guard didSeek else {
                    endPlayback()
                    return
                }
                isReady = true
            }

            player.play()
        } catch {
            if !Task.isCancelled {
                endPlayback()
            }
        }
    }

    private func updateProgress(position: TimeInterval, start: TimeInterval, end: TimeInterval) {
        if position.isFinite {
            playbackProgress = min(max((position - start) / (end - start), 0), 1)
        }
    }

    private func pause() {
        if !isReady {
            endPlayback()
            return
        }

        playTask?.cancel()
        playTask = nil
        isPlaybackRequested = false
        player.pause()
        if hasStarted {
            hasStarted = false
            onStopped?()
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
        activeCardID = nil
        activeScopeID = nil
        playbackProgress = nil
        onStarted = nil
        onStopped = nil
        didStop?()
    }
}

private final class BibleCardAudioObservations {
    enum Event: Sendable {
        case playing
        case position(TimeInterval)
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
        position = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 10), queue: .main) { time in
            let seconds = time.seconds
            Task { @MainActor in receive(.position(seconds)) }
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
