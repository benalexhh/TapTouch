import CoreGraphics
import Testing
@testable import TapTouchCore

@Suite struct DisplayMapperTests {
    let left = DisplayMapper(bounds: CGRect(x: -800, y: 0, width: 800, height: 500))
    let right = DisplayMapper(bounds: CGRect(x: 1728, y: 200, width: 800, height: 500))
    let above = DisplayMapper(bounds: CGRect(x: 100, y: -500, width: 800, height: 500))
    let below = DisplayMapper(bounds: CGRect(x: 0, y: 1117, width: 800, height: 500))

    @Test func center() { #expect(left.point(x: 0.5, y: 0.5) == CGPoint(x: -400, y: 250)) }
    @Test func topLeft() { #expect(left.point(x: 0, y: 0) == CGPoint(x: -800, y: 0)) }
    @Test func bottomRightStaysInside() { #expect(left.point(x: 1, y: 1) == CGPoint(x: -1, y: 499)) }
    @Test func clampsBelowZero() { #expect(right.point(x: -0.2, y: -3) == CGPoint(x: 1728, y: 200)) }
    @Test func clampsAboveOne() { #expect(above.point(x: 7, y: 7) == CGPoint(x: 899, y: -1)) }
    @Test func belowMain() { #expect(below.point(x: 0.25, y: 0.5) == CGPoint(x: 200, y: 1367)) }
    @Test func delta() { #expect(left.delta(dx: 0.1, dy: -0.1) == CGVector(dx: 80, dy: -50)) }
}
