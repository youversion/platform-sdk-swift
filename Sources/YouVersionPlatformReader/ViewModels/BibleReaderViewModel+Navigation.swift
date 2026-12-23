import SwiftUI
import YouVersionPlatformCore
import YouVersionPlatformUI

/// Used to distinguish between an intentional user scroll and an automatic reader scroll.
private let userScrollThreshold: CGFloat = 2

extension BibleReaderViewModel {
    var chapterMetadata: BibleChapter? {
        version?.book(with: reference.bookId)?.chapters?.first {
            $0.passageId == reference.chapterPassageId
                || $0.id == reference.chapterPassageId
                || $0.id == String(reference.chapter)
        }
    }

    var audioRequest: ReaderAudioViewModel.LoadRequest {
        let reference = audioReference
        return ReaderAudioViewModel.LoadRequest(
            reference: reference,
            verseNumbers: reference == nil ? [] : indexedVerseNumbers,
            isWaitingForVersion: !showBookIntro && version?.id != self.reference.versionId
        )
    }

    /// Returns the complete verse index when all rows identify a verse.
    private var indexedVerseNumbers: Set<Int> {
        guard let verses = chapterMetadata?.verses else {
            return []
        }
        let prefix = reference.chapterPassageId + "."
        let numbers = verses.compactMap { verse -> Int? in
            if let id = verse.id, let number = Int(id), number > 0 {
                return number
            }
            guard let passageID = verse.passageId ?? verse.id, passageID.hasPrefix(prefix),
                  let number = Int(passageID.dropFirst(prefix.count)), number > 0 else {
                return nil
            }
            return number
        }
        return numbers.count == verses.count ? Set(numbers) : []
    }

    var audioReference: BibleReference? {
        guard version?.id == reference.versionId && !showBookIntro else {
            return nil
        }
        return showsFullChapter ? reference.chapterReference : reference
    }

    /// Returns the adjacent indexed chapter. Book introductions are a text-only stop.
    func adjacentChapter(isNext: Bool) -> BibleReference? {
        guard let books = version?.books, let index = books.firstIndex(where: { $0.id == reference.bookId }) else {
            return nil
        }
        let chapters = chapterNumbers(in: books[index])
        let chapter = if isNext {
            chapters.filter { $0 > reference.chapter }.min()
        } else {
            chapters.filter { $0 < reference.chapter }.max()
        }
        if let chapter {
            return BibleReference(versionId: reference.versionId, bookId: reference.bookId, chapter: chapter)
        }

        let step = isNext ? 1 : -1
        for bookIndex in stride(from: index + step, to: isNext ? books.count : -1, by: step) {
            let book = books[bookIndex]
            let chapters = chapterNumbers(in: book)
            if let bookID = book.id, let chapter = isNext ? chapters.min() : chapters.max() {
                return BibleReference(versionId: reference.versionId, bookId: bookID, chapter: chapter)
            }
        }
        return nil
    }

    private func chapterNumbers(in book: BibleBook) -> [Int] {
        guard let bookID = book.id, let chapters = book.chapters else {
            return []
        }
        let prefix = bookID + "."
        return chapters.compactMap { chapter in
            for id in [chapter.passageId, chapter.id, chapter.title].compactMap({ $0 }) {
                let number = id.hasPrefix(prefix) ? String(id.dropFirst(prefix.count)) : id
                if let chapterNumber = Int(number), chapterNumber > 0 {
                    return chapterNumber
                }
            }
            return nil
        }
    }

    private var chapterWithBookIntro: Int? {
        guard let book = version?.book(with: reference.bookId), book.intro != nil else {
            return nil
        }
        return chapterNumbers(in: book).min() ?? 1
    }

    /// Indicates whether the existing reader arrow can navigate, including book introductions.
    func canNavigateChapter(isNext: Bool) -> Bool {
        guard version != nil else {
            return false
        }
        if isNext && showBookIntro {
            return true
        }
        if !isNext && !showBookIntro && reference.chapter == chapterWithBookIntro {
            return true
        }
        return adjacentChapter(isNext: isNext) != nil
    }

    /// Moves the reader to a chapter chosen by its audio controls.
    func goToAudioChapter(_ destination: BibleReference) {
        isChangingChapter = true
        removeVerseSelection()
        clearFocus()
        reference = destination
        showBookIntro = false
        resetScrollStateForNewChapter()
    }

    func goToPreviousChapter() {
        navigateChapter(isNext: false)
    }

    func goToNextChapter() {
        navigateChapter(isNext: true)
    }

    private func navigateChapter(isNext: Bool) {
        guard version != nil else {
            return
        }
        isChangingChapter = true
        removeVerseSelection()
        if showBookIntro && isNext {
            let chapter = chapterWithBookIntro ?? 1
            reference = BibleReference(versionId: reference.versionId, bookId: reference.bookId, chapter: chapter)
            showBookIntro = false
        } else if !isNext && !showBookIntro && reference.chapter == chapterWithBookIntro {
            showBookIntro = true
        } else if let destination = adjacentChapter(isNext: isNext) {
            let crossesBook = destination.bookId != reference.bookId
            reference = destination
            showBookIntro = isNext && crossesBook && version?.book(with: destination.bookId)?.intro != nil
        }
        resetScrollStateForNewChapter()
    }

    /// Acts on any pending request from `readerNavigation`.
    func handleNavigationRequest(from readerNavigation: BibleReaderNavigation) {
        guard let request = readerNavigation.pendingRequest else {
            return
        }
        readerNavigation.clearPendingRequest()
        if request.shouldFocus && !request.scrollsToVerse {
            removeVerseSelection()
            focusReference(request.reference)
        } else {
            Task {
                await goToReference(request.reference, showsFullChapter: request.showsFullChapter, shouldFocus: request.shouldFocus)
            }
        }
    }

    func goToReference(_ reference: BibleReference, showsFullChapter: Bool = false, shouldFocus: Bool = false) async {
        await onHeaderSelectionChange(reference, showIntro: false)
        if reference == self.reference {
            self.showsFullChapter = showsFullChapter
            setScrollTarget(shouldFocus: shouldFocus)
        } else {
            finishChapterChange()
        }
    }

    func removeVerseSelection() {
        selectedVerses.removeAll()
        withAnimation(verseActionsDrawerAnimation) {
            showingVerseActionsDrawer = false
        }
    }

    /// Tracks the scroll position while keeping layout changes out of scroll direction and focus decisions.
    func handleScroll(offset: CGFloat, isLayoutChange: Bool = false, keepsChromeVisible: Bool = false) {
        let previousOffset = lastScrollOffset
        lastScrollOffset = offset
        guard !isChangingChapter && !isLayoutChange else {
            return
        }

        // An intentional user scroll clears the focus.
        if focusedReference != nil && abs(offset - previousOffset) > userScrollThreshold {
            clearFocus()
        }

        let threshold: CGFloat = 10
        let animation: Animation? = isReduceMotionEnabled ? nil : .easeInOut(duration: 0.1)
        // offset is the content's minY in the scroll viewport: 0 at top,
        // negative while scrolled down, positive when rubber-banding past top.
        if offset >= 0 || keepsChromeVisible {
            withAnimation(animation) { showChrome = true }
        } else if abs(offset - previousOffset) >= threshold {
            if offset < previousOffset - threshold {
                withAnimation(animation) { showChrome = false }
            } else if offset > previousOffset + threshold {
                withAnimation(animation) { showChrome = true }
            }
        }
    }

    func handleVerseTap(reference: BibleReference, actionType: String, footnotes: [BibleFootnote], allowsVerseSelection: Bool = true) {
        if actionType == BibleVersionRendering.LinkSchemes.footnote.rawValue {
            showingFootnotes = true
            footnotesToDisplay = footnotes
            return
        }

        clearFocus()

        if let onVerseTap {
            onVerseTap(reference)
            return
        }
        guard allowsVerseSelection else {
            return
        }
        if selectedVerses.contains(reference) {
            selectedVerses.remove(reference)
        } else {
            selectedVerses.insert(reference)
        }
        withAnimation(verseActionsDrawerAnimation) {
            showingVerseActionsDrawer = !selectedVerses.isEmpty
        }
    }

    func shareableVerseText(references: [BibleReference]) async -> String {
        guard !references.isEmpty else {
            return ""
        }
        var pieces: [String] = []
        for reference in references {
            let referenceText = try? await BibleVersionRendering.plainTextOf(reference)
            pieces.append(referenceText ?? .localized("shareableVerse.unavailable"))
        }
        return pieces.joined(separator: "\n")
    }

    var shareableURLAndTitleForSelection: (URL, String)? {
        let references = BibleReference.referencesByMerging(references: Array(selectedVerses).sorted())
        return shareableURLAndTitleFor(references: references)
    }

    func shareableURLAndTitleFor(references: [BibleReference]) -> (URL, String)? {
        guard let version,
              !references.isEmpty,
              // Bug, maybe: this URL only points to the first reference in possibly several.
              // Discontiguous selection could benefit from multiple urls... 
              let url = version.shareUrl(reference: references.first!)
        else {
            return nil
        }
        // the below would be nicer if it could emit e.g. "John 1:2, 4" instead of "John 1:2, John 1:4"
        let referenceTitles = references.map( { version.displayTitle(for: $0, includesVersionAbbreviation: true) })
        let referenceTitlesJoined = referenceTitles.joined(separator: .localized("shareableVerse.referencesSeparator"))

        return (url, referenceTitlesJoined)
    }

    @discardableResult
    // swiftlint:disable:next var_over_func
    func handleVerseActionCopy() -> Task<Void, Never>? {
        guard !selectedVerses.isEmpty else {
            return nil
        }
        let references = BibleReference.referencesByMerging(references: Array(selectedVerses).sorted())
        removeVerseSelection()
        return Task {
            let t = await shareableVerseText(references: references)
            if let (url, title) = shareableURLAndTitleFor(references: references) {
                let data = "\(t)\n\(title)\n\(url.absoluteString)"
                #if canImport(UIKit)
#if !os(tvOS)
                UIPasteboard.general.string = data
#endif
                #endif
            }
        }
    }

    func onHeaderSelectionChange(_ reference: BibleReference, showIntro: Bool) async {
        isChangingChapter = true
        removeVerseSelection()
        clearFocus()
        do {
            if version?.id != reference.versionId {
                let newVersion = try await versionsViewModel.versionRepository.version(withId: reference.versionId)
                versionsViewModel.switchToVersion(newVersion)
                versionsViewModel.myVersions.insert(newVersion)
            }
            self.reference = reference
            self.showBookIntro = showIntro
            resetScrollStateForNewChapter()
        } catch {
            YouVersionPlatformLogger.error("Error loading version/chapter: \(error)", category: "Reader")
        }
    }

}
