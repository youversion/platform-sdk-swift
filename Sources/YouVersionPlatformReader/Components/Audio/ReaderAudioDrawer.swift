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
    @State private var expandedHeight: CGFloat?
    @State private var compactHeight: CGFloat?
    let navigation: Navigation
    let isInLyrics: Bool

    private static let transportIconWidth: CGFloat = 24
    private static let transportTouchWidth: CGFloat = 44

    enum Navigation {
        case verses
        case chapters(destination: (Bool) -> BibleReference?, navigate: (BibleReference) -> Void)
    }

    private enum TransportStep: String {
        case chapter
        case verse
    }

    var body: some View {
        VStack(spacing: 8) {
            header
            if let recording = audio.recording, !audio.isChangingChapter {
                if showsDrawer {
                    ReaderAudioTransport { transportControls }
                    timeline(recording: recording)
                    recordingDetails(recording)
                } else {
                    attribution(title: recording.title, copyright: recording.copyright)
                }
            } else {
                if showsDrawer {
                    transportControls
                        .disabled(true)
                        .opacity(0.45)
                        .accessibilityHidden(true)
                }
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: loadingHeight == nil ? nil : .infinity)
                    .padding(.vertical, 8)
                    .accessibilityIdentifier("readerAudioChapterLoading")
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            if audio.recording != nil && !audio.isChangingChapter {
                if showsDrawer {
                    expandedHeight = height
                } else {
                    compactHeight = height
                }
            }
        }
        .frame(height: loadingHeight, alignment: .top)
        .padding(.horizontal, isInLyrics ? 18 : 12)
        .padding(.top, isInLyrics && showsDrawer ? 12 : 0)
        .padding(.bottom, isInLyrics ? 14 : 12)
        .background {
            let shape = RoundedRectangle(cornerRadius: 20)
            if isInLyrics {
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
        .padding(.horizontal, isInLyrics ? 16 : 12)
        .padding(.bottom, isInLyrics ? 10 : 6)
        .onChange(of: audio.recording?.clip) { _, _ in
            scrubPosition = nil
        }
    }

    private var showsDrawer: Bool {
        isInLyrics ? audio.showsDrawer : audio.readerChrome.showsDrawer
    }

    private var loadingHeight: CGFloat? {
        guard audio.isChangingChapter else {
            return nil
        }
        return showsDrawer ? expandedHeight : compactHeight
    }

    private var header: some View {
        ZStack {
            if let reference = reader.audioReference ?? audio.loadedReference {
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
                audioButton(
                    showsDrawer ? "chevron.down" : "chevron.up",
                    identifier: showsDrawer ? "readerAudioCollapse" : "readerAudioExpand",
                    action: audio.toggleDrawer
                )
                .foregroundStyle(reader.readerTextMutedColor)
                .accessibilityLabel(
                    showsDrawer ? String.localizedPendingSync("audio.collapseControls") :
                        String.localizedPendingSync("audio.expandControls")
                )
                Spacer()
                if !showsDrawer && audio.recording != nil {
                    audioButton(
                        audio.isPlaying ? "pause.fill" : "play.fill",
                        identifier: "readerAudioCollapsedPlayPause",
                        action: audio.togglePlayback
                    )
                } else if !isInLyrics && audio.recording != nil {
                    audioButton("text.alignleft", identifier: "readerAudioShowLyrics", action: audio.openLyrics)
                    .accessibilityLabel(String.localized("versionInfo.readButton"))
                    .disabled(audio.isChangingChapter)
                }
            }
        }
    }

    private var transportControls: some View {
        HStack(spacing: 24) {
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
        .fixedSize(horizontal: true, vertical: false)
    }

    private func verseButton(isNext: Bool) -> some View {
        let verse = audio.adjacentVerse(isNext: isNext)
        return transportButton(
            .verse,
            isNext: isNext,
            identifier: isNext ? "readerAudioNextVerse" : "readerAudioPreviousVerse"
        ) {
            audio.moveVerse(isNext: isNext)
        }
        .accessibilityLabel(Text(verbatim: verse?.textReferences.map { reference in
            reader.version?.displayTitle(for: reference, includesVersionAbbreviation: false) ?? reference.passageId
        }.formatted(.list(type: .and)) ?? ""))
        .disabled(verse == nil)
    }

    @ViewBuilder
    private func chapterButton(isNext: Bool) -> some View {
        if case .chapters(let destination, let navigate) = navigation {
            let reference = destination(isNext)
            transportButton(
                .chapter,
                isNext: isNext,
                identifier: isNext ? "readerAudioNextChapter" : "readerAudioPreviousChapter"
            ) {
                if let reference, !audio.isChangingChapter {
                    navigate(reference)
                }
            }
            .accessibilityLabel(String.localized(isNext ? "nextChapterAriaLabel" : "previousChapterAriaLabel"))
            .disabled(reference == nil || audio.isChangingChapter)
        }
    }

    private func timeline(recording: BibleAudioRecording.Passage) -> some View {
        VStack(spacing: 0) {
            ReaderAudioTransport {
                if let verse = recording.displayedVerse(at: scrubPosition ?? audio.position) {
                    Text(verseIndicator(for: verse.textReferences))
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(reader.readerSurfacePrimaryColor, in: .capsule)
                        .accessibilityIdentifier("readerAudioVerseIndicator")
                }
            }
            HStack(spacing: 8) {
                speedMenu
                ReaderAudioTransport { scrubbingControls(clip: recording.clip) }
                if audio.loadedReference?.verseStart == nil {
                    sleepTimerMenu
                }
            }
            .font(.caption.monospacedDigit())
        }
    }

    private func verseIndicator(for references: [BibleReference]) -> String {
        let ranges = references.compactMap { reference -> String? in
            guard let start = reference.verseStart, let end = reference.verseEnd else {
                return nil
            }
            return start == end ? start.formatted(.number.grouping(.never)) :
                "\(start.formatted(.number.grouping(.never)))–\(end.formatted(.number.grouping(.never)))"
        }
        let isSingleVerse = references.count == 1 && references.first?.verseStart == references.first?.verseEnd
        let format = isSingleVerse ? String.localizedPendingSync("audio.verseIndicator") :
            String.localizedPendingSync("audio.versesIndicator")
        let placeholder = isSingleVerse ? "{{verse}}" : "{{verses}}"
        return format.replacingOccurrences(of: placeholder, with: ranges.formatted(.list(type: .and)))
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
        if isInLyrics {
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
            Picker(selection: Binding(get: { audio.sleepTimerDuration }, set: { audio.setSleepTimer($0) })) {
                Text(String.localized("audio.sleepTimerOff")).tag(nil as Duration?)
                ForEach(ReaderAudioViewModel.sleepTimerOptions, id: \.self) { duration in
                    Text(timerLabel(duration)).tag(Optional(duration))
                }
            } label: {
                Text(String.localized("audio.sleepTimer"))
            }
        } label: {
            Image(systemName: audio.sleepTimerDuration == nil ? "clock" : "clock.fill")
                .font(.body.weight(.medium))
                .readerIconButton()
        }
        .menuStyle(.borderlessButton)
        .accessibilityLabel(String.localized("audio.sleepTimer"))
        .accessibilityValue(audio.sleepTimerDuration.map(timerLabel) ?? String.localized("audio.sleepTimerOff"))
        .accessibilityIdentifier("readerAudioSleepTimer")
    }

    private func timerLabel(_ duration: Duration) -> String {
        duration.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    @ViewBuilder
    private func recordingDetails(_ recording: BibleAudioRecording.Passage) -> some View {
        if audio.recordings.count > 1 {
            narratorMenu(recording: recording)
        } else if !isInLyrics {
            Text(verbatim: narratorTitle(for: recording)).font(.caption)
        }

        if isInLyrics {
            attribution(title: recording.title, copyright: recording.copyright)
        } else if let copyright = recording.copyright {
            Text(verbatim: copyright.split(whereSeparator: \.isWhitespace).joined(separator: " "))
                .font(.caption2)
                .foregroundStyle(reader.readerTextMutedColor)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
    }

    private func narratorMenu(recording: BibleAudioRecording.Passage) -> some View {
        let selectedTitle = narratorTitle(for: recording)
        return Menu {
            ForEach(audio.recordings) { option in
                let isSelected = option.id == recording.id
                let title = narratorTitle(for: option)
                Button {
                    audio.selectRecording(id: option.id)
                } label: {
                    if isSelected {
                        Label(title, systemImage: "checkmark")
                    } else {
                        Text(verbatim: title)
                    }
                }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .menuActionDismissBehavior(.enabled)
            }
        } label: {
            HStack(spacing: 6) {
                if isInLyrics {
                    Text(String.localized("audio.switchNarrator"))
                } else {
                    Text(verbatim: selectedTitle)
                }
                Image(systemName: "chevron.down")
                    .accessibilityHidden(true)
            }
            .font(.caption.weight(.medium))
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .overlay {
                if isInLyrics {
                    Capsule().strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuOrder(.fixed)
        .accessibilityValue(Text(verbatim: selectedTitle))
        .accessibilityIdentifier("readerAudioNarrator")
    }

    private func narratorTitle(for recording: BibleAudioRecording.Passage) -> String {
        guard recording.isDramatized else {
            return recording.title
        }
        return String.localizedPendingSync("audio.dramatizedNarrator")
            .replacingOccurrences(of: "{{narrator}}", with: recording.title)
    }

    private func attribution(title: String, copyright: String?) -> some View {
        Button {
            showsAttribution = true
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: (copyright ?? title).split(whereSeparator: \.isWhitespace).joined(separator: " "))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                Image(systemName: "chevron.forward")
                    .accessibilityHidden(true)
            }
            .font(.caption)
            .foregroundStyle(reader.readerTextMutedColor)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("readerAudioAttribution")
#if os(tvOS)
        .sheet(isPresented: $showsAttribution) {
            attributionDetails(title: title, copyright: copyright)
        }
#else
        .popover(isPresented: $showsAttribution) {
            attributionDetails(title: title, copyright: copyright)
                .presentationCompactAdaptation(.popover)
        }
#endif
    }

    private func attributionDetails(title: String, copyright: String?) -> some View {
        VStack(spacing: 8) {
            Text(verbatim: title)
                .font(.subheadline.weight(.semibold))
            if let copyright, copyright != title {
                Text(verbatim: copyright)
                    .font(.caption)
            }
            Button(String.localized("close")) { showsAttribution = false }
        }
        .multilineTextAlignment(.center)
        .padding()
    }

    private func transportButton(
        _ step: TransportStep,
        isNext: Bool,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        let direction = isNext ? "next" : "previous"
        let imageWidth: CGFloat = step == .chapter ? 24.2 : 25.4
        let imageHeight: CGFloat? = step == .chapter ? 22 : nil
        // Center the visible artwork within the transparent SVG canvas and space the row by that width.
        let artworkWidth: CGFloat = step == .chapter ? 19.6 : Self.transportIconWidth
        let centerOffset = (imageWidth - artworkWidth) / 2
        return Button(action: action) {
            Image("audio-\(direction)-\(step.rawValue)", bundle: .YouVersionReaderBundle)
                .resizable()
                .scaledToFit()
                .frame(width: imageWidth, height: imageHeight)
                .offset(x: isNext ? -centerOffset : centerOffset)
                .flipsForRightToLeftLayoutDirection(true)
                .frame(width: Self.transportTouchWidth, height: Self.transportTouchWidth)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .padding(.horizontal, (artworkWidth - Self.transportTouchWidth) / 2)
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
