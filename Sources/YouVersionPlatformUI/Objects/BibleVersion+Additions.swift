import Foundation
import YouVersionPlatformCore

public extension BibleVersion {
    func bookName(_ bookId: String) -> String? {
        guard let book = book(with: bookId) else {
            return nil
        }
        return book.title ?? book.fullTitle
    }
    // Example: "https://www.bible.com/bible/3034/1SA.3.10.BSB"
    func shareUrl(reference: BibleReference) -> URL? {
        let prefix = "https://www.bible.com/bible/\(id)/"
        let book = reference.bookId
        let version = (localizedAbbreviation?.isEmpty == false ? localizedAbbreviation : nil) ?? 
                     (abbreviation?.isEmpty == false ? abbreviation : nil) ?? 
                     String(id)
        
        let urlString = if let verseStart = reference.verseStart {
            if let verseEnd = reference.verseEnd, verseStart != verseEnd {
                "\(prefix)\(book).\(reference.chapter).\(verseStart)-\(verseEnd).\(version)"
            } else {
                "\(prefix)\(book).\(reference.chapter).\(verseStart).\(version)"
            }
        } else {
            "\(prefix)\(book).\(reference.chapter).\(version)"
        }

        return URL(string: urlString)
    }

    func displayTitle(for reference: BibleReference, includesVersionAbbreviation: Bool = true) -> String {
        var referenceOnlyChunks = titleChunks(for: reference)
        if isRightToLeft {
            referenceOnlyChunks.reverse()
        }
        let referenceOnlyTitle = referenceOnlyChunks.joined()
        var titleChunks = [referenceOnlyTitle]
        
        if includesVersionAbbreviation, let abbreviation = localizedAbbreviation ?? abbreviation {
            titleChunks.append(abbreviation)
            if isRightToLeft {
                titleChunks.reverse()
            }
        }
        return titleChunks.joined(separator: " ")
    }

    private func titleChunks(for reference: BibleReference) -> [String] {
        let bookId = reference.bookId
        let bookName = bookName(bookId) ?? bookId

        let hasOneChapter = chapterLabels(bookId).count == 1
        let chapterSeparator = hasOneChapter ? " " : ":"
        let bookAndChapterSeparator = hasOneChapter ? "" : " "
        let chapter = hasOneChapter ? "" : String(reference.chapter)

        if reference.verseEnd == 999 {
            // Whole chapter
            return [bookName, bookAndChapterSeparator, chapter]
        }

        guard let verseStart = reference.verseStart else {
            // Whole chapter
            return [bookName, bookAndChapterSeparator, chapter]
        }

        guard let verseEnd = reference.verseEnd else {
            assertionFailure("BibleReference verseEnd should be set when verseStart is set.")
            return [bookName, bookAndChapterSeparator, chapter]
        }

        if verseStart == verseEnd {
            // Single verse
            return [bookName, bookAndChapterSeparator, chapter, chapterSeparator, String(verseStart)]
        } else {
            // Verse range
            return [bookName, bookAndChapterSeparator, chapter, chapterSeparator, String(verseStart), "-", String(verseEnd)]
        }
    }
}

extension BibleVersion {
    /// The attribution to show with this version's text: its copyright, or its promotional content when the copyright is blank.
    var attributionText: String? {
        [copyright, promotionalContent]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
    }
}
