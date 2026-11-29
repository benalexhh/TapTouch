import CoreGraphics
import Testing
@testable import TapTouchCore

func near(_ a: CGVector, _ dx: Double, _ dy: Double) -> Bool {
    abs(a.dx - dx) < 1e-9 && abs(a.dy - dy) < 1e-9
}

@Suite struct PointerAccelerationTests {
    let a = PointerAcceleration()

    @Test func slowMovementUsesMinGain() { #expect(near(a.pointerDelta(dx: 1.0 / 217, dy: 0, dt: 0.1), 2.5, 0)) }
    @Test func fastMovementUsesMaxGain() { #expect(near(a.pointerDelta(dx: 10.0 / 217, dy: 0, dt: 0.01), 80, 0)) }
    @Test func midSpeedInterpolates() { #expect(near(a.pointerDelta(dx: 1.65 / 217, dy: 0, dt: 0.01), 8.6625, 0)) }
    @Test func verticalUsesPadHeight() { #expect(near(a.pointerDelta(dx: 0, dy: 1.0 / 136, dt: 0.1), 0, 2.5)) }
    @Test func negativeDirectionKeepsSign() { #expect(near(a.pointerDelta(dx: -1.0 / 217, dy: 0, dt: 0.1), -2.5, 0)) }
    @Test func zeroOrNegativeIntervalIsSafe() {
        #expect(near(a.pointerDelta(dx: 1.0 / 217, dy: 0, dt: 0), 2.5, 0))
        #expect(near(a.pointerDelta(dx: 1.0 / 217, dy: 0, dt: -1), 2.5, 0))
    }
    @Test func longPauseDoesNotSlowTheFirstStep() {
        #expect(near(a.pointerDelta(dx: 10.0 / 217, dy: 0, dt: 5), 10 * (2.5 + 5.5 * 70 / 270), 0))
    }
    @Test func zeroMovementIsZero() { #expect(a.pointerDelta(dx: 0, dy: 0, dt: 0.01) == .zero) }
}

@Suite struct PointerConfinementTests {
    let main = CGRect(x: 0, y: 0, width: 1728, height: 1117)
    let second = CGRect(x: 1728, y: 200, width: 1920, height: 1080)

    func move(_ x: Double, _ y: Double, _ dx: Double, _ dy: Double, _ screens: [CGRect]) -> CGPoint {
        PointerConfinement.move(from: CGPoint(x: x, y: y), by: CGVector(dx: dx, dy: dy), within: screens)
    }

    @Test func freeMoveInsideOneScreen() { #expect(move(100, 100, 50, -20, [main]) == CGPoint(x: 150, y: 80)) }
    @Test func clampsAtOuterEdges() {
        #expect(move(10, 10, -500, -500, [main]) == CGPoint(x: 0, y: 0))
        #expect(move(1700, 1100, 500, 500, [main]) == CGPoint(x: 1727, y: 1116))
    }
    @Test func crossesToAdjacentScreen() { #expect(move(1700, 500, 100, 0, [main, second]) == CGPoint(x: 1800, y: 500)) }
    @Test func slidesAlongEdgeWhereNoNeighbour() { #expect(move(1700, 100, 100, 0, [main, second]) == CGPoint(x: 1727, y: 100)) }
    @Test func neverLeavesAllowedScreens() {
        for (dx, dy) in [(1e9, 0.0), (-1e9, 0.0), (0.0, 1e9), (0.0, -1e9), (1e9, -1e9), (-3000.0, 4000.0)] {
            let p = move(900, 500, dx, dy, [main, second])
            #expect(main.contains(p) || second.contains(p))
        }
    }
    @Test func tapOnTheLeftIsNeverEntered() {
        #expect(move(5, 300, -400, 0, [main]) == CGPoint(x: 0, y: 300))
    }
    @Test func noScreensKeepsLocation() { #expect(move(5, 6, 100, 100, []) == CGPoint(x: 5, y: 6)) }
}

/// Das Tap liegt zwischen zwei anderen Bildschirmen: Der Zeiger darf nicht gefangen sein.
@Suite struct PointerPassThroughTests {
    let left = CGRect(x: 0, y: 0, width: 1000, height: 800)
    let tap = CGRect(x: 1000, y: 0, width: 800, height: 500)
    let right = CGRect(x: 1800, y: 0, width: 1000, height: 800)

    @Test func touchpadMoveSkipsOverTheTapToTheDisplayBeyond() {
        let p = PointerConfinement.move(from: CGPoint(x: 990, y: 100), by: CGVector(dx: 30, dy: 0),
                                        within: [left, right], avoiding: tap)
        #expect(p == CGPoint(x: 1800, y: 100))
    }

    @Test func skipsInTheOtherDirectionToo() {
        let p = PointerConfinement.move(from: CGPoint(x: 1805, y: 100), by: CGVector(dx: -20, dy: 0),
                                        within: [left, right], avoiding: tap)
        #expect(p == CGPoint(x: 999, y: 100))
    }

    @Test func staysAtTheEdgeWhenNothingLiesBeyond() {
        let p = PointerConfinement.move(from: CGPoint(x: 990, y: 100), by: CGVector(dx: 30, dy: 0),
                                        within: [left], avoiding: tap)
        #expect(p == CGPoint(x: 999, y: 100))
    }

    @Test func passThroughFindsTheFarSide() {
        #expect(PointerConfinement.passThrough(from: CGPoint(x: 995, y: 300), across: tap, to: [left, right]) == CGPoint(x: 1800, y: 300))
        #expect(PointerConfinement.passThrough(from: CGPoint(x: 1801, y: 300), across: tap, to: [left, right]) == CGPoint(x: 999, y: 300))
    }

    @Test func passThroughIsNilWhenNoDisplayLiesBeyond() {
        #expect(PointerConfinement.passThrough(from: CGPoint(x: 995, y: 300), across: tap, to: [left]) == nil)
        #expect(PointerConfinement.passThrough(from: CGPoint(x: 1200, y: 600), across: tap, to: [left]) == nil)   // kam von unten
    }
}
