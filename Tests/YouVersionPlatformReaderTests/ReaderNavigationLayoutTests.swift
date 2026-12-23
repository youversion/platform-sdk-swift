import Testing
@testable import YouVersionPlatformReader

@Suite struct ReaderNavigationLayoutTests {
    @Test func defaultsToBottomWithSearchInUpperBar() {
        let layout = ReaderNavigationLayout(tabLocation: .none, hasVerticalToolbar: false)
        #expect(layout.placement == .bottomBar)
        #expect(layout.upperAction == .search)
        #expect(layout.menuActions.isEmpty)
        #expect(!layout.usesSystemToolbar)
    }

    /// A shared stack or vertical toolbar owns top actions but never the bottom audio slot.
    @Test(arguments: [false, true], [false, true])
    func nativeAudioAndSearchPlacement(isCompact: Bool, hasAudio: Bool) {
        for usesVerticalToolbar in [false, true] {
            let usage: BibleReaderNavigationStackUsage = usesVerticalToolbar ? .justForReader : .shared
            let top = ReaderNavigationLayout(navigationStackUsage: usage, tabLocation: .bottom,
                                             hasVerticalToolbar: usesVerticalToolbar, showsPlayButton: hasAudio, isCompact: isCompact)
            let bottom = ReaderNavigationLayout(navigationStackUsage: usage, tabLocation: .top,
                                                hasVerticalToolbar: usesVerticalToolbar, showsPlayButton: hasAudio, isCompact: isCompact)
            #expect(top.usesSystemToolbar && bottom.usesSystemToolbar)
            #expect(!top.showsPlayBesidePicker)
            #expect(top.actions == (isCompact && hasAudio ? [] : [.search]))
            #expect(top.menuActions == (isCompact && hasAudio ? [.search] : []))
            #expect(bottom.showsPlayBesidePicker == hasAudio)
            #expect(bottom.actions == [.search])
            #expect(bottom.menuActions.isEmpty)
        }
    }

    /// Custom toolbars move Search to overflow only when Play occupies its slot.
    @Test(arguments: [false, true], [false, true])
    func searchMovesToOverflowOnlyOnCompactTopBars(isCompact: Bool, hasAudio: Bool) {
        let top = ReaderNavigationLayout(tabLocation: .bottom, hasVerticalToolbar: false, showsPlayButton: hasAudio, isCompact: isCompact)
        let bottom = ReaderNavigationLayout(tabLocation: .top, hasVerticalToolbar: false, showsPlayButton: hasAudio, isCompact: isCompact)
        #expect(top.showsPlayBesidePicker == (!isCompact && hasAudio))
        #expect(top.upperAction == (isCompact && hasAudio ? nil : .search))
        #expect(top.menuActions == (isCompact && hasAudio ? [.search] : []))
        #expect(bottom.upperAction == .search)
        #expect(bottom.menuActions.isEmpty)
    }

    @Test func horizontalTabsOverridePreferredEdge() {
        let topTabs = ReaderNavigationLayout(preferredPlacement: .topBar,
                                             tabLocation: .top, hasVerticalToolbar: false)
        let bottomTabs = ReaderNavigationLayout(tabLocation: .bottom, hasVerticalToolbar: false)
        #expect(topTabs.placement == .bottomBar)
        #expect(bottomTabs.placement == .topBar)
        #expect(bottomTabs.upperAction == .search)
        #expect(bottomTabs.menuActions.isEmpty)
    }

    @Test func verticalToolbarMovesChapterArrowsOutOfCustomBar() {
        let layout = ReaderNavigationLayout(navigationStackUsage: .shared,
                                            tabLocation: .bottom, hasVerticalToolbar: true)
        #expect(layout.usesSystemToolbar)
        #expect(layout.upperAction == nil)
        #expect(layout.menuActions.isEmpty)
        #expect(layout.usesSystemChapterNavigation)
        #expect(layout.placement == .topBar)
    }

    @Test(arguments: [BibleReaderNavigationStackUsage.none, .shared, .justForReader], [false, true])
    func sharedStacksHostActionsWhileOnlyVerticalToolbarsHostChapterArrows(usage: BibleReaderNavigationStackUsage, verticalPlacement: Bool) {
        let layout = ReaderNavigationLayout(
            navigationStackUsage: usage,
            tabLocation: .bottom,
            hasVerticalToolbar: verticalPlacement
        )
        #expect(layout.usesSystemToolbar == (usage == .shared || (usage != .none && verticalPlacement)))
        #expect(layout.usesSystemChapterNavigation == (usage != .none && verticalPlacement))
        #expect(layout.placement == .topBar)
        if layout.usesSystemToolbar {
            #expect(layout.upperAction == nil)
            #expect(layout.menuActions.isEmpty)
            #expect(layout.actions == [.search])
        } else {
            #expect(layout.upperAction == .search)
            #expect(layout.menuActions.isEmpty)
        }
    }

    @Test(arguments: [ReaderTabLocation.none, .top, .bottom])
    func sharedActionsStayInHostToolbarRegardlessOfPickerEdge(tabLocation: ReaderTabLocation) {
        let layout = ReaderNavigationLayout(navigationStackUsage: .shared,
                                            tabLocation: tabLocation, hasVerticalToolbar: false)
        #expect(layout.usesSystemToolbar)
        #expect(!layout.usesSystemChapterNavigation)
        #expect(layout.upperAction == nil)
        #expect(layout.menuActions.isEmpty)
        #expect(layout.actions == [.search])
    }

    @Test func verticalPlacementKeepsCustomControlsByDefault() {
        let layout = ReaderNavigationLayout(tabLocation: .none, hasVerticalToolbar: true)
        #expect(!layout.usesSystemToolbar)
    }

    @Test func otherTabPlacementHonorsPreference() {
        let layout = ReaderNavigationLayout(preferredPlacement: .topBar,
                                            tabLocation: .other, hasVerticalToolbar: false)
        #expect(layout.placement == .topBar)
    }

}
