import SwiftUI

struct FootnoteTarget {
    let link: URL
    let bounds: CGRect

    init(link: URL, run: CGRect) {
        self.link = link
        let icon = Self.iconBounds(for: run)
        let inset = min(0, (icon.height - 44) / 2)
        bounds = icon.insetBy(dx: inset, dy: inset)
    }

    /// The renderer raises the square icon above the placeholder's baseline.
    static func iconBounds(for run: CGRect) -> CGRect {
        CGRect(x: run.minX, y: run.minY - run.height / 4, width: run.height, height: run.height)
    }

    fileprivate func distance(to point: CGPoint) -> CGFloat {
        hypot(bounds.midX - point.x, bounds.midY - point.y)
    }
}

extension Array where Element == FootnoteTarget {
    /// Expanded targets can overlap within a verse or across adjacent lines.
    func footnoteLink(at point: CGPoint) -> URL? {
        filter { $0.bounds.contains(point) }.min { $0.distance(to: point) < $1.distance(to: point) }?.link
    }
}

#if !os(tvOS)
/// Resolve overlaps across paragraph boundaries in the chapter's coordinate space.
struct FootnoteHitTargets: ViewModifier {
    let hasFootnotes: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *), hasFootnotes {
            content.overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                FootnoteTargets(layouts: layouts)
            }
        } else {
            content
        }
    }
}

@available(iOS 18.0, *)
private struct FootnoteTargets: View {
    @Environment(\.openURL) private var openURL
    let layouts: Text.LayoutKey.Value

    var body: some View {
        GeometryReader { proxy in
            let targets = targets(in: proxy)
            ForEach(targets.indices, id: \.self) { index in
                let bounds = targets[index].bounds
                Color.clear
                    .frame(width: bounds.width, height: bounds.height)
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        let point = CGPoint(x: location.x + bounds.minX, y: location.y + bounds.minY)
                        if let link = targets.footnoteLink(at: point) {
                            openURL(link)
                        }
                    }
                    .position(x: bounds.midX, y: bounds.midY)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func targets(in proxy: GeometryProxy) -> [FootnoteTarget] {
        layouts.flatMap { anchored in
            let origin = proxy[anchored.origin]
            return anchored.layout.flatMap { line in
                line.compactMap { run -> FootnoteTarget? in
                    guard let link = run[BibleTextView.RenderHowAttribute.self]?.footnoteLink else {
                        return nil
                    }
                    return FootnoteTarget(link: link, run: run.typographicBounds.rect.offsetBy(dx: origin.x, dy: origin.y))
                }
            }
        }
    }
}
#endif
