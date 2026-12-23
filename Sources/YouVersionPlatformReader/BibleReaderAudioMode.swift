/// The presentation opened by the Reader's Play button.
public struct BibleReaderAudioMode: Equatable, Sendable {
    private let usesDrawer: Bool

    /// Shows the narrated passage in a focused view. This is the default.
    public static let lyrics = BibleReaderAudioMode(usesDrawer: false)

    /// Keeps the chapter visible, marking timed verses and showing collapsible controls.
    public static let drawer = BibleReaderAudioMode(usesDrawer: true)
}
