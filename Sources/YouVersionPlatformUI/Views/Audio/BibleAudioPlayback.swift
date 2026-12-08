import AVFoundation
import Observation
import YouVersionPlatformCore

/// Coordinates the single active Bible audio session.
@MainActor
@Observable
final class BibleAudioPlayback {
    static let shared = BibleAudioPlayback()
    private static let endTimeTolerance: TimeInterval = 0.02

    private(set) var activeOwnerID: UUID?
    private(set) var isPlaybackRequested = false
    private(set) var playbackProgress: Double?

    @ObservationIgnored private var isSeeking = false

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
        }

        self.onStarted = onStarted
        self.onStopped = onStopped
        isPlaybackRequested = true
        schedulePlayback(clip: clip)
    }

    /// Stops playback for this owner, for example when it changes passage.
    func stop(ownerID: UUID) {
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

    private func schedulePlayback(clip: BibleAudioClip) {
        playTask?.cancel()
        isSeeking = !isReady
        playTask = Task { [weak self] in
            await self?.preparePlayback(clip: clip)
        }
    }

    private func preparePlayback(clip: BibleAudioClip) async {
        YouVersionPlatformLogger.debug(
            "Preparing clip: start=\(clip.startSeconds)s end=\(clip.endSeconds)s", category: "Audio"
        )
        do {
            try Task.checkCancellation()
            if !isReady {
                let asset = AVURLAsset(url: clip.url)
                let duration = try await asset.load(.duration)
                try Task.checkCancellation()
                let durationSeconds = duration.seconds
                guard durationSeconds.isFinite && clip.endSeconds <= durationSeconds + Self.endTimeTolerance else {
                    YouVersionPlatformLogger.error(
                        "Invalid clip bounds: duration=\(durationSeconds)s end=\(clip.endSeconds)s", category: "Audio"
                    )
                    endPlayback()
                    return
                }

                let item = AVPlayerItem(asset: asset)
                let from = CMTime(seconds: clip.startSeconds, preferredTimescale: 1000)
                let end = min(CMTime(seconds: clip.endSeconds, preferredTimescale: 1000), duration)
                guard from < end else {
                    YouVersionPlatformLogger.error("Clip start must precede its end", category: "Audio")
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
                        logTransport("Playing")
                        if isPlaybackRequested && !hasStarted && player.timeControlStatus == .playing {
                            hasStarted = true
                            updateProgress(position: player.currentTime().seconds, start: from.seconds, end: end.seconds)
                            onStarted?()
                        }
                    case .waiting:
                        logTransport("Waiting")
                    case .position:
                        if hasStarted && isPlaybackRequested && !isSeeking {
                            updateProgress(position: player.currentTime().seconds, start: from.seconds, end: end.seconds)
                        }
                    case .paused:
                        if hasStarted && !isSeeking && player.timeControlStatus == .paused {
                            pause()
                        }
                    case .interrupted:
                        logTransport("Interrupted")
                        pause()
                    case .ended:
                        if !isSeeking && player.currentTime().seconds >= end.seconds - Self.endTimeTolerance {
                            endPlayback()
                        }
                    case .failed(let failure):
                        YouVersionPlatformLogger.error("Player item failed: \(failure)", category: "Audio")
                        endPlayback()
                    }
                }
            }

            if !isReady {
                let time = CMTime(seconds: clip.startSeconds, preferredTimescale: 1000)
                let didSeek = await player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
                try Task.checkCancellation()
                guard didSeek else {
                    YouVersionPlatformLogger.error("Player did not reach the requested seek position", category: "Audio")
                    endPlayback()
                    return
                }
            }

            isReady = true
            isSeeking = false
            if isPlaybackRequested {
#if !os(macOS)
                configureAudioSessionIfNeeded()
#endif
                player.play()
                logTransport("Play requested")
            }
        } catch {
            if !Task.isCancelled {
                YouVersionPlatformLogger.error("Preparing clip failed: \(audioErrorCode(error))", category: "Audio")
                endPlayback()
            }
        }
    }

#if !os(macOS)
    private func configureAudioSessionIfNeeded() {
        guard YouVersionPlatformConfiguration.shouldAutomaticallyConfigureBibleAudioSession else {
            return
        }
        let session = AVAudioSession.sharedInstance()
        guard session.category == .soloAmbient && session.mode == .default && session.categoryOptions.isEmpty else {
            return
        }
        do {
            try session.setCategory(.playback)
        } catch {
            YouVersionPlatformLogger.error("Setting Bible audio session category failed: \(audioErrorCode(error))", category: "Audio")
        }
    }
#endif

    private func logTransport(_ event: String) {
        let waiting = player.reasonForWaitingToPlay?.rawValue ?? "none"
        YouVersionPlatformLogger.debug(
            "\(event): rate=\(player.rate) position=\(player.currentTime().seconds)s muted=\(player.isMuted) " +
                "playerVolume=\(player.volume) waiting=\(waiting)",
            category: "Audio"
        )
#if !os(macOS)
        let session = AVAudioSession.sharedInstance()
        let outputs = session.currentRoute.outputs.map { $0.portType.rawValue }.joined(separator: ", ")
        YouVersionPlatformLogger.debug(
            "\(event) session: category=\(session.category.rawValue) mode=\(session.mode.rawValue) " +
                "outputVolume=\(session.outputVolume) outputs=[\(outputs)]",
            category: "Audio"
        )
#endif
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
        activeOwnerID = nil
        activeScopeID = nil
        playbackProgress = nil
        isSeeking = false
        onStarted = nil
        onStopped = nil
        didStop?()
    }
}

private func audioErrorCode(_ error: any Error) -> String {
    let error = error as NSError
    return "\(error.domain) (\(error.code))"
}

private final class BibleAudioObservations {
    enum Event: Sendable {
        case playing
        case waiting
        case position
        case paused
        case interrupted
        case ended
        case failed(String)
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
            case .waitingToPlayAtSpecifiedRate:
                Task { @MainActor in receive(.waiting) }
            @unknown default:
                break
            }
        }
        itemStatus = item.observe(\.status, options: [.initial]) { item, _ in
            if item.status == .failed {
                let failure = item.error.map(audioErrorCode) ?? "no underlying error reported"
                Task { @MainActor in receive(.failed(failure)) }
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
            center.addObserver(forName: AVPlayerItem.failedToPlayToEndTimeNotification, object: item, queue: nil) { notification in
                let error = notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? any Error
                let failure = error.map(audioErrorCode) ?? "no underlying error reported"
                Task { @MainActor in receive(.failed(failure)) }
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
