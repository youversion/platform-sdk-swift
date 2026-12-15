import Foundation
import Testing
@testable import YouVersionPlatformUI

struct FootnoteTargetTests {
    @Test func targetSurroundsPaintedIconWithoutShrinkingLargeIcons() throws {
        let link = try #require(URL(string: "footnote://1/JHN.3.16#first"))
        let target = FootnoteTarget(link: link, run: CGRect(x: 12, y: 16, width: 20, height: 16))
        #expect(target.bounds == CGRect(x: -2, y: -2, width: 44, height: 44))
        let large = FootnoteTarget(link: link, run: CGRect(x: 0, y: 12, width: 60, height: 48))
        #expect(large.bounds == CGRect(x: 0, y: 0, width: 48, height: 48))
    }

    @Test func neighboringFootnotesRouteToNearestFragment() throws {
        let first = try #require(URL(string: "footnote://1/JHN.3.16#first"))
        let next = try #require(URL(string: "footnote://1/JHN.3.16#next"))
        let targets = [
            FootnoteTarget(link: first, run: CGRect(x: 12, y: 16, width: 20, height: 16)),
            FootnoteTarget(link: next, run: CGRect(x: 32, y: 16, width: 20, height: 16))
        ]
        #expect(targets.footnoteLink(at: CGPoint(x: 21, y: 20)) == first)
        #expect(targets.footnoteLink(at: CGPoint(x: 38, y: 20)) == next)
        #expect(targets.footnoteLink(at: CGPoint(x: 40, y: 43)) == nil)
    }

    @Test func overlappingLinesPreferTheCloserIconRegardlessOfDrawOrder() throws {
        let upper = try #require(URL(string: "footnote://1/a"))
        let lower = try #require(URL(string: "footnote://1/b"))
        let targets = [
            FootnoteTarget(link: lower, run: CGRect(x: 12, y: 44, width: 20, height: 16)),
            FootnoteTarget(link: upper, run: CGRect(x: 12, y: 16, width: 20, height: 16))
        ]
        #expect(targets.footnoteLink(at: CGPoint(x: 20, y: 30)) == upper)
        #expect(targets.footnoteLink(at: CGPoint(x: 20, y: 40)) == lower)
    }
}
