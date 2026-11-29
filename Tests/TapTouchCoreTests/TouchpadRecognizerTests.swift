import Testing
@testable import TapTouchCore

/// Spielt Pakete ab und sammelt alle Aktionen.
func play(_ g: inout TouchpadRecognizer, _ steps: [(Double, [TouchContact])]) -> [TouchpadAction] {
    steps.flatMap { g.update(contacts: $0.1, time: $0.0) }
}

/// Vergleicht mit Toleranz: Bewegungen sind Differenzen von Gleitkommazahlen.
func same(_ a: [TouchpadAction], _ b: [TouchpadAction]) -> Bool {
    guard a.count == b.count else { return false }
    return zip(a, b).allSatisfy { x, y in
        switch (x, y) {
        case (.move(let ax, let ay), .move(let bx, let by)), (.scroll(let ax, let ay), .scroll(let bx, let by)):
            return abs(ax - bx) < 1e-9 && abs(ay - by) < 1e-9
        default:
            return x == y
        }
    }
}

let padLeftClick: [TouchpadAction] = [.buttonDown(.left, clickCount: 1), .buttonUp(.left, clickCount: 1)]
let padRightClick: [TouchpadAction] = [.buttonDown(.right, clickCount: 1), .buttonUp(.right, clickCount: 1)]

@Suite struct TouchpadRecognizerMoveAndTapTests {
    @Test func touchDownEmitsNothing() {
        var g = TouchpadRecognizer()
        #expect(g.update(contacts: [c(0, 0.5, 0.5)], time: 0) == [])
    }

    @Test func movementBelowThresholdEmitsNothing() {
        var g = TouchpadRecognizer()
        #expect(play(&g, [(0, [c(0, 0.5, 0.5)]), (0.01, [c(0, 0.505, 0.5)])]) == [])
    }

    @Test func crossingThresholdEmitsWholeDistance() {
        var g = TouchpadRecognizer()
        let actions = play(&g, [(0, [c(0, 0.5, 0.5)]), (0.01, [c(0, 0.505, 0.5)]), (0.02, [c(0, 0.52, 0.5)])])
        #expect(same(actions, [.move(dx: 0.02, dy: 0)]))
    }

    @Test func furtherMovementEmitsPacketDeltas() {
        var g = TouchpadRecognizer()
        _ = play(&g, [(0, [c(0, 0.5, 0.5)]), (0.01, [c(0, 0.52, 0.5)])])
        #expect(same(g.update(contacts: [c(0, 0.55, 0.48)], time: 0.02), [.move(dx: 0.03, dy: -0.02)]))
        #expect(g.update(contacts: [c(0, 0.55, 0.48)], time: 0.03) == [])
    }

    @Test func liftAfterMovingEmitsNoClick() {
        var g = TouchpadRecognizer()
        _ = play(&g, [(0, [c(0, 0.5, 0.5)]), (0.01, [c(0, 0.52, 0.5)])])
        #expect(g.update(contacts: [], time: 0.02) == [])
    }

    @Test func quickTapClicks() {
        var g = TouchpadRecognizer()
        #expect(play(&g, [(0, [c(0, 0.5, 0.5)]), (0.1, [])]) == padLeftClick)
    }

    @Test func slowTapDoesNothing() {
        var g = TouchpadRecognizer()
        #expect(play(&g, [(0, [c(0, 0.5, 0.5)]), (0.4, [])]) == [])
    }

    @Test func changedFingerIdRestartsTheTouch() {
        var g = TouchpadRecognizer()
        _ = play(&g, [(0, [c(0, 0.2, 0.2)]), (0.01, [c(0, 0.3, 0.2)])])
        #expect(g.update(contacts: [c(5, 0.8, 0.8)], time: 0.02) == [])
        #expect(same(g.update(contacts: [c(5, 0.82, 0.8)], time: 0.03), [.move(dx: 0.02, dy: 0)]))
    }

    @Test func cancelWithoutButtonEmitsNothing() {
        var g = TouchpadRecognizer()
        _ = g.update(contacts: [c(0, 0.5, 0.5)], time: 0)
        #expect(g.cancel() == [])
        #expect(g.isButtonHeld == false)
    }
}

@Suite struct TouchpadRecognizerGestureTests {
    let doubleClick: [TouchpadAction] = [.buttonDown(.left, clickCount: 2), .buttonUp(.left, clickCount: 2)]
    func two(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> [TouchContact] { [c(0, x0, y0), c(1, x1, y1)] }
    func tapSteps(at t: Double) -> [(Double, [TouchContact])] { [(t, [c(0, 0.5, 0.5)]), (t + 0.05, [])] }

    @Test func doubleTapSendsClickCountTwo() {
        var g = TouchpadRecognizer()
        #expect(play(&g, tapSteps(at: 0) + tapSteps(at: 0.2)) == padLeftClick + doubleClick)
    }

    @Test func tapsTooFarInTimeAreSingleClicks() {
        var g = TouchpadRecognizer()
        #expect(play(&g, tapSteps(at: 0) + tapSteps(at: 1)) == padLeftClick + padLeftClick)
    }

    @Test func tripleTapThirdCountsAsOne() {
        var g = TouchpadRecognizer()
        #expect(play(&g, tapSteps(at: 0) + tapSteps(at: 0.2) + tapSteps(at: 0.4)) == padLeftClick + doubleClick + padLeftClick)
    }

    @Test func tapThenDragHoldsButtonWhileMoving() {
        var g = TouchpadRecognizer()
        _ = play(&g, tapSteps(at: 0))
        #expect(g.update(contacts: [c(0, 0.5, 0.5)], time: 0.2) == [])
        #expect(same(g.update(contacts: [c(0, 0.53, 0.5)], time: 0.25), [.buttonDown(.left, clickCount: 1), .move(dx: 0.03, dy: 0)]))
        #expect(g.isButtonHeld)
        #expect(same(g.update(contacts: [c(0, 0.6, 0.5)], time: 0.9), [.move(dx: 0.07, dy: 0)]))
        #expect(g.update(contacts: [], time: 1.0) == [.buttonUp(.left, clickCount: 1)])
        #expect(g.isButtonHeld == false)
    }

    @Test func tapAfterDragIsASingleClickAgain() {
        var g = TouchpadRecognizer()
        _ = play(&g, tapSteps(at: 0) + [(0.2, [c(0, 0.5, 0.5)]), (0.25, [c(0, 0.6, 0.5)]), (0.3, [])])
        #expect(play(&g, tapSteps(at: 0.4)) == padLeftClick)
    }

    @Test func twoFingerTapRightClicks() {
        var g = TouchpadRecognizer()
        #expect(play(&g, [(0, two(0.4, 0.5, 0.6, 0.5)), (0.1, [])]) == padRightClick)
    }

    @Test func lateSecondFingerDoesNotLeftClick() {
        var g = TouchpadRecognizer()
        let actions = play(&g, [(0, [c(0, 0.4, 0.5)]), (0.03, two(0.4, 0.5, 0.6, 0.5)), (0.08, [c(1, 0.6, 0.5)]), (0.1, [])])
        #expect(actions == padRightClick)
    }

    @Test func twoFingerHoldTooLongDoesNothing() {
        var g = TouchpadRecognizer()
        #expect(play(&g, [(0, two(0.4, 0.5, 0.6, 0.5)), (0.6, [])]) == [])
    }

    @Test func rightClickIsNotFollowedByDoubleClick() {
        var g = TouchpadRecognizer()
        _ = play(&g, [(0, two(0.4, 0.5, 0.6, 0.5)), (0.1, [])])
        #expect(play(&g, tapSteps(at: 0.2)) == padLeftClick)
    }

    @Test func twoFingerMoveScrollsByMidpoint() {
        var g = TouchpadRecognizer()
        #expect(g.update(contacts: two(0.4, 0.5, 0.6, 0.5), time: 0) == [])
        #expect(same(g.update(contacts: two(0.4, 0.6, 0.6, 0.6), time: 0.05), [.scroll(dx: 0, dy: 0.1)]))
        #expect(same(g.update(contacts: two(0.3, 0.65, 0.5, 0.65), time: 0.1), [.scroll(dx: -0.1, dy: 0.05)]))
    }

    @Test func scrollNeverPressesAButton() {
        var g = TouchpadRecognizer()
        let actions = play(&g, [(0, two(0.4, 0.5, 0.6, 0.5)), (0.05, two(0.4, 0.7, 0.6, 0.7)), (0.9, two(0.4, 0.2, 0.6, 0.2)), (1.0, [])])
        #expect(actions.count == 2)
        #expect(actions.allSatisfy { if case .scroll = $0 { true } else { false } })
    }

    @Test func liftingOneFingerDuringScrollStopsQuietly() {
        var g = TouchpadRecognizer()
        _ = play(&g, [(0, two(0.4, 0.5, 0.6, 0.5)), (0.05, two(0.4, 0.7, 0.6, 0.7))])
        #expect(play(&g, [(0.1, [c(1, 0.6, 0.7)]), (0.15, [c(1, 0.9, 0.1)]), (0.2, [])]) == [])
    }

    @Test func changedFingerPairDoesNotJumpTheScroll() {
        var g = TouchpadRecognizer()
        _ = play(&g, [(0, two(0.4, 0.5, 0.6, 0.5)), (0.05, two(0.4, 0.7, 0.6, 0.7))])
        #expect(g.update(contacts: [c(0, 0.4, 0.7), c(7, 0.9, 0.1)], time: 0.1) == [])
    }

    @Test func secondFingerWhileMovingStopsQuietly() {
        var g = TouchpadRecognizer()
        _ = play(&g, [(0, [c(0, 0.2, 0.5)]), (0.05, [c(0, 0.4, 0.5)])])
        #expect(play(&g, [(0.1, [c(0, 0.45, 0.5), c(1, 0.8, 0.8)]), (0.15, [c(0, 0.6, 0.5), c(1, 0.9, 0.9)]), (0.2, [])]) == [])
    }

    @Test func secondFingerDuringDragReleasesButton() {
        var g = TouchpadRecognizer()
        _ = play(&g, tapSteps(at: 0) + [(0.2, [c(0, 0.5, 0.5)]), (0.25, [c(0, 0.6, 0.5)])])
        #expect(g.update(contacts: [c(0, 0.65, 0.5), c(1, 0.2, 0.2)], time: 0.3) == [.buttonUp(.left, clickCount: 1)])
        #expect(play(&g, [(0.35, [c(0, 0.9, 0.5)]), (0.4, [])]) == [])
    }

    @Test func thirdFingerCancelsQuietly() {
        var g = TouchpadRecognizer()
        let actions = play(&g, [(0, two(0.4, 0.5, 0.6, 0.5)), (0.05, two(0.4, 0.5, 0.6, 0.5) + [c(2, 0.8, 0.5)]), (0.1, [])])
        #expect(actions == [])
    }

    @Test func cancelDuringDragReleasesButton() {
        var g = TouchpadRecognizer()
        _ = play(&g, tapSteps(at: 0) + [(0.2, [c(0, 0.5, 0.5)]), (0.25, [c(0, 0.6, 0.5)])])
        #expect(g.cancel() == [.buttonUp(.left, clickCount: 1)])
        #expect(g.isButtonHeld == false)
    }
}
