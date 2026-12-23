import SwiftUI

extension BibleTextView {
    /// The vertical extent of each verse in the chapter, including lines split across text blocks.
    @available(iOS 18.0, *)
    package static func verseBounds(in layouts: Text.LayoutKey.Value, proxy: GeometryProxy) -> [Int: CGRect] {
        var bounds: [Int: CGRect] = [:]
        for anchored in layouts {
            let origin = proxy[anchored.origin]
            for line in anchored.layout {
                let frame = line.typographicBounds.rect.offsetBy(dx: origin.x, dy: origin.y)
                for run in line {
                    if let number = run[RenderHowAttribute.self]?.verseNumber {
                        bounds[number] = bounds[number, default: .null].union(frame)
                    }
                }
            }
        }
        return bounds
    }
}

extension EnvironmentValues {
    @Entry package var tracksReadAlongBlocks = false
}

/// SwiftUI on iOS 17 exposes block bounds but cannot report individual text lines.
struct ReadAlongBlock: ViewModifier {
    @Environment(\.tracksReadAlongBlocks) private var tracksBlocks
    let block: BibleTextBlock

    func body(content: Content) -> some View {
        if tracksBlocks {
            content.anchorPreference(key: ReadAlongBlockKey.self, value: .bounds) { anchor in
                let verses = Set(block.text.asAttributedString.runs[\.bibleReference].compactMap { $0.0?.verseStart })
                return Dictionary(uniqueKeysWithValues: verses.map { ($0, [anchor]) })
            }
        } else {
            content
        }
    }
}

package struct ReadAlongBlockKey: PreferenceKey {
    package static var defaultValue: [Int: [Anchor<CGRect>]] { [:] }

    /// Preserves every block when a verse crosses paragraph boundaries.
    package static func reduce(value: inout [Int: [Anchor<CGRect>]], nextValue: () -> [Int: [Anchor<CGRect>]]) {
        value.merge(nextValue(), uniquingKeysWith: +)
    }
}
