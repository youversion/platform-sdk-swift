import SwiftUI
import YouVersionPlatformCore
import YouVersionPlatformUI

/// The same transport controls serve Lyrics and the reader, with navigation supplied by the host.
struct ReaderAudioDrawer: View {
    @Environment(ReaderAudioViewModel.self) private var audio
    @Environment(BibleReaderViewModel.self) private var reader
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .caption) private var speedPopoverWidth = 84
    @State private var showsSpeedOptions = false
    @State private var showsAttribution = false
    @State private var scrubPosition: TimeInterval?
    let navigation: Navigation

    enum Navigation {
        case verses
        case chapters(destination: (Bool) -> BibleReference?, navigate: (BibleReference) -> Void)
    }

    var body: some View {
        VStack(spacing: 8) {
            header
            if let recording = audio.recording {
                ReaderAudioTransport { transportControls }
                timeline(clip: recording.clip)
                recordingDetails(recording)
            } else {
                ProgressView()
                    .padding()
            }
        }
        .padding(.horizontal, audio.showsLyrics ? 18 : 12)
        .padding(.bottom, audio.showsLyrics ? 14 : 12)
        .background {
            let shape = RoundedRectangle(cornerRadius: 20)
            if audio.showsLyrics {
                shape.fill(colorScheme == .light ? Color.white : reader.readerButtonPrimaryColor)
                    .overlay {
                        shape.strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                    }
            } else {
                shape.fill(reader.readerButtonPrimaryColor)
                    .shadow(color: reader.readerDropShadowColor.opacity(0.18), radius: 6)
            }
        }
        .frame(maxWidth: 600)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, audio.showsLyrics ? 16 : 12)
        .padding(.bottom, audio.showsLyrics ? 10 : 6)
        .onChange(of: audio.recording?.clip) { _, _ in
            scrubPosition = nil
        }
    }

    private var header: some View {
        ZStack {
            if let reference = audio.loadedReference ?? reader.audioReference {
                VStack(spacing: 3) {
                    Text(verbatim: reader.version?.displayTitle(for: reference, includesVersionAbbreviation: false)
                         ?? reference.chapterPassageId)
                        .font(.subheadline.weight(.semibold))
                    if let version = reader.version?.localizedAbbreviation ?? reader.version?.abbreviation {
                        Text(verbatim: version)
                            .font(.caption)
                            .foregroundStyle(reader.readerTextMutedColor)
                    }
                }
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 48)
                .accessibilityAddTraits(.isHeader)
            }
            HStack {
                audioButton("chevron.down", identifier: "readerAudioCollapse", action: audio.toggleDrawer)
                    .accessibilityLabel(String.localized("close"))
                Spacer()
                if !audio.showsLyrics && audio.recording != nil {
                    audioButton("text.alignleft", identifier: "readerAudioShowLyrics", action: audio.openLyrics)
                    .accessibilityLabel(String.localized("versionInfo.readButton"))
                }
            }
        }
    }

    private var transportControls: some View {
        HStack(spacing: 6) {
            chapterButton(isNext: false)
            verseButton(isNext: false)
            Button(action: audio.togglePlayback) {
                Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(reader.readerCanvasPrimaryColor)
                    .frame(width: 58, height: 58)
                    .background(reader.readerTextPrimaryColor, in: .circle)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("readerAudioPlayPause")
            verseButton(isNext: true)
            chapterButton(isNext: true)
        }
    }

    private func verseButton(isNext: Bool) -> some View {
        let icon: String
        switch navigation {
        case .verses:
            icon = isNext ? "forward.end.fill" : "backward.end.fill"
        case .chapters:
            icon = isNext ? "forward.fill" : "backward.fill"
        }
        let verse = audio.adjacentVerse(isNext: isNext)
        return audioButton(icon, identifier: isNext ? "readerAudioNextVerse" : "readerAudioPreviousVerse") {
            audio.moveVerse(isNext: isNext)
        }
        .accessibilityLabel(Text(verbatim: verse.map {
            reader.version?.displayTitle(for: $0.reference, includesVersionAbbreviation: false)
                ?? $0.reference.passageId
        } ?? ""))
        .disabled(verse == nil)
    }

    @ViewBuilder
    private func chapterButton(isNext: Bool) -> some View {
        if case .chapters(let destination, let navigate) = navigation {
            let reference = destination(isNext)
            let icon = isNext ? "forward.end.fill" : "backward.end.fill"
            audioButton(icon, identifier: isNext ? "readerAudioNextChapter" : "readerAudioPreviousChapter") {
                if let reference {
                    navigate(reference)
                }
            }
            .accessibilityLabel(String.localized(isNext ? "nextChapterAriaLabel" : "previousChapterAriaLabel"))
            .disabled(reference == nil)
        }
    }

    private func timeline(clip: BibleAudioClip) -> some View {
        HStack(spacing: 8) {
            speedMenu
            ReaderAudioTransport { scrubbingControls(clip: clip) }
            if audio.loadedReference?.verseStart == nil {
                sleepTimerMenu
            }
        }
        .font(.caption.monospacedDigit())
    }

    private func scrubbingControls(clip: BibleAudioClip) -> some View {
        let elapsed = (scrubPosition ?? audio.position) - clip.startSeconds
        return HStack(spacing: 8) {
            Text(verbatim: timestamp(elapsed))
                .accessibilityHidden(true)
            slider(clip: clip)
            Text(verbatim: "−\(timestamp(clip.duration - elapsed))")
                .accessibilityHidden(true)
        }
    }

    private func slider(clip: BibleAudioClip) -> some View {
        let position = Binding(
            get: { scrubPosition ?? audio.position },
            set: { value in
                if scrubPosition == nil {
                    audio.seek(to: value)
                } else {
                    scrubPosition = value
                }
            }
        )
#if os(tvOS)
        return HStack {
            Button { audio.seek(to: audio.position - 5) } label: { Image(systemName: "gobackward.5") }
            ProgressView(value: position.wrappedValue - clip.startSeconds, total: clip.duration)
            Button { audio.seek(to: audio.position + 5) } label: { Image(systemName: "goforward.5") }
        }
        .accessibilityIdentifier("readerAudioPosition")
#else
        return Slider(value: position, in: clip.startSeconds...clip.endSeconds) { isEditing in
            if isEditing {
                scrubPosition = audio.position
            } else if let target = scrubPosition {
                scrubPosition = nil
                audio.seek(to: target)
            }
        }
        .tint(reader.readerTextPrimaryColor)
        .accessibilityValue(Text(verbatim: timestamp(position.wrappedValue - clip.startSeconds)))
        .accessibilityIdentifier("readerAudioPosition")
#endif
    }

    @ViewBuilder
    private var speedMenu: some View {
        if audio.showsLyrics {
#if os(tvOS)
            nativeSpeedMenu
#else
            Button {
                showsSpeedOptions = true
            } label: {
                speedLabel(audio.rate)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("readerAudioSpeed")
            .popover(isPresented: $showsSpeedOptions, attachmentAnchor: .rect(.bounds), arrowEdge: .bottom) {
                VStack(spacing: 0) {
                    speedOptions
                }
                .frame(width: speedPopoverWidth)
                .padding(6)
                .buttonStyle(.plain)
                .presentationCompactAdaptation(.popover)
            }
#endif
        } else {
            nativeSpeedMenu
        }
    }

    private var nativeSpeedMenu: some View {
        Menu {
            speedOptions
        } label: {
            speedLabel(audio.rate)
        }
        .menuStyle(.borderlessButton)
        .accessibilityIdentifier("readerAudioSpeed")
    }

    private var speedOptions: some View {
        ForEach([Float(2), 1.5, 1.25, 1, 0.75], id: \.self) { rate in
            Button {
                audio.setRate(rate)
                showsSpeedOptions = false
            } label: {
                Text(verbatim: rateLabel(rate))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
    }

    private func speedLabel(_ rate: Float) -> some View {
        Text(verbatim: rateLabel(rate))
            .font(.caption.weight(.semibold))
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
    }

    private var sleepTimerMenu: some View {
        Menu {
            Picker(selection: Binding(get: { audio.sleepTimerDuration }, set: audio.setSleepTimer)) {
                Text(ReaderAudioStrings.sleepTimerOff).tag(nil as Duration?)
                ForEach(ReaderAudioViewModel.sleepTimerOptions, id: \.self) { duration in
                    Text(timerLabel(duration)).tag(Optional(duration))
                }
            } label: {
                Text(ReaderAudioStrings.sleepTimer)
            }
        } label: {
            Image(systemName: audio.sleepTimerDuration == nil ? "clock" : "clock.fill")
                .font(.body.weight(.medium))
                .readerIconButton()
        }
        .menuStyle(.borderlessButton)
        .accessibilityLabel(ReaderAudioStrings.sleepTimer)
        .accessibilityValue(audio.sleepTimerDuration.map(timerLabel) ?? ReaderAudioStrings.sleepTimerOff)
        .accessibilityIdentifier("readerAudioSleepTimer")
    }

    private func timerLabel(_ duration: Duration) -> String {
        duration.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    @ViewBuilder
    private func recordingDetails(_ recording: BibleAudioRecording.Passage) -> some View {
        if let title = recording.title {
            let namedRecordings = audio.recordings.filter { $0.title != nil }
            if namedRecordings.count > 1 {
                narratorMenu(recording: recording, title: title, choices: namedRecordings)
            } else if !audio.showsLyrics {
                Text(verbatim: title).font(.caption)
            }
            if audio.showsLyrics {
                attribution(title: title, publisher: recording.publisherName)
            }
        }
        if !audio.showsLyrics, let publisher = recording.publisherName, publisher != recording.title {
            Text(verbatim: publisher)
                .font(.caption2)
                .foregroundStyle(reader.readerTextMutedColor)
        }
    }

    private func narratorMenu(
        recording: BibleAudioRecording.Passage,
        title: String,
        choices: [BibleAudioRecording.Passage]
    ) -> some View {
        Menu {
            ForEach(choices) { option in
                if let title = option.title {
                    let isSelected = option.id == recording.id
                    Button {
                        audio.selectRecording(id: option.id)
                    } label: {
                        if isSelected {
                            Label(title, systemImage: "checkmark")
                        } else {
                            narratorTitle(title, isDramatized: option.isDramatized)
                        }
                    }
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .menuActionDismissBehavior(.enabled)
                }
            }
        } label: {
            HStack(spacing: 6) {
                if audio.showsLyrics {
                    Text(ReaderAudioStrings.switchNarrator)
                } else {
                    narratorTitle(title, isDramatized: recording.isDramatized)
                }
                Image(systemName: "chevron.down")
                    .accessibilityHidden(true)
            }
            .font(.caption.weight(.medium))
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .overlay {
                if audio.showsLyrics {
                    Capsule().strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .accessibilityValue(Text(verbatim: title))
        .accessibilityIdentifier("readerAudioNarrator")
    }

    private func attribution(title: String, publisher: String?) -> some View {
        Button {
            showsAttribution = true
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: "© \(title)")
                    .lineLimit(1)
                Image(systemName: "chevron.forward")
                    .accessibilityHidden(true)
            }
            .font(.caption)
            .foregroundStyle(reader.readerTextMutedColor)
            .frame(maxWidth: 210, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("readerAudioAttribution")
#if os(tvOS)
        .sheet(isPresented: $showsAttribution) {
            attributionDetails(title: title, publisher: publisher)
        }
#else
        .popover(isPresented: $showsAttribution) {
            attributionDetails(title: title, publisher: publisher)
                .presentationCompactAdaptation(.popover)
        }
#endif
    }

    private func attributionDetails(title: String, publisher: String?) -> some View {
        VStack(spacing: 8) {
            Text(verbatim: "© \(title)")
                .font(.subheadline.weight(.semibold))
            if let publisher, publisher != title {
                Text(verbatim: publisher)
                    .font(.caption)
            }
            Button(String.localized("close")) { showsAttribution = false }
        }
        .multilineTextAlignment(.center)
        .padding()
    }

    @ViewBuilder
    private func narratorTitle(_ title: String, isDramatized: Bool) -> some View {
        if isDramatized {
            Label(title, systemImage: "theatermasks")
        } else {
            Text(verbatim: title)
        }
    }

    private func audioButton(_ icon: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .readerIconButton()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private func rateLabel(_ rate: Float) -> String {
        "\(rate.formatted())×"
    }

    private func timestamp(_ seconds: TimeInterval) -> String {
        Duration.seconds(max(0, seconds.rounded(.down))).formatted(.time(pattern: .minuteSecond))
    }
}

/// Tracks the rapidly changing playback position without refreshing open menus.
private struct ReaderAudioTransport<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 8, content: content)
    }
}
