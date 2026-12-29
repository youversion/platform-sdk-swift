import SwiftUI

/// A mark drawn on or beside a whole verse, such as an underline or a line in the leading margin.
///
/// Use a preset and give it a color with ``tinted(_:)``, for example `.underline.tinted(.orange)`.
/// Decorations are drawn behind the text from its layout and never change where text wraps.
/// The leading presets draw in the margin before the text, so leave room for them with padding.
public struct BibleVerseDecorationStyle: Equatable, Sendable {
    enum Shape: Equatable, Sendable {
        case underline
        case outline
        case leadingBracket
        case leadingLine
    }

    public let color: Color
    let shape: Shape

    private init(shape: Shape, color: Color = .accentColor) {
        self.shape = shape
        self.color = color
    }

    /// A line just below the baseline of each line of the verse's text.
    public static let underline = BibleVerseDecorationStyle(shape: .underline)
    /// A rounded outline around the verse's text, on the same edges as a highlight.
    public static let outline = BibleVerseDecorationStyle(shape: .outline)
    /// A bracket in the leading margin, as tall as the verse's lines.
    public static let leadingBracket = BibleVerseDecorationStyle(shape: .leadingBracket)
    /// A straight line in the leading margin, as tall as the verse's lines.
    public static let leadingLine = BibleVerseDecorationStyle(shape: .leadingLine)

    /// Returns this decoration drawn in `color`.
    public func tinted(_ color: Color) -> BibleVerseDecorationStyle {
        BibleVerseDecorationStyle(shape: shape, color: color)
    }
}
