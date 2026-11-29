import Testing
@testable import TapTouchCore

func c(_ id: Int, _ x: Double, _ y: Double) -> TouchContact { TouchContact(id: id, x: x, y: y) }

@Suite struct GestureRecognizerTapTests {
    @Test func touchDownAloneEmitsNothing() {
        var g = GestureRecognizer()
        #expect(g.update(contacts: [c(0, 0.5, 0.5)], time: 0) == [])
        #expect(g.isIdle == false)
    }

    @Test func tapClicksAtTouchDownPosition() {
        var g = GestureRecognizer()
        _ = g.update(contacts: [c(0, 0.5, 0.5)], time: 0)
        _ = g.update(contacts: [c(0, 0.505, 0.5)], time: 0.05)
        #expect(g.update(contacts: [], time: 0.1) == [
            .buttonDown(.left, x: 0.5, y: 0.5, clickCount: 1),
            .buttonUp(.left, x: 0.5, y: 0.5, clickCount: 1),
        ])
    }

    @Test func sequenceEndsAfterDoubleTapWindow() {
        var g = GestureRecognizer()
        _ = g.update(contacts: [c(0, 0.5, 0.5)], time: 0)
        _ = g.update(contacts: [], time: 0.1)
        #expect(g.tick(time: 0.3) == [])
        #expect(g.tick(time: 0.46) == [.sequenceEnded])
        #expect(g.tick(time: 0.6) == [])
        #expect(g.isIdle)
    }

    @Test func cancelWhileFingerDownEmitsNothingAndResets() {
        var g = GestureRecognizer()
        _ = g.update(contacts: [c(0, 0.5, 0.5)], time: 0)
        #expect(g.cancel() == [])
        #expect(g.isIdle)
        #expect(g.update(contacts: [], time: 0.1) == [])
    }
}

/// Spielt Pakete nacheinander ab und sammelt alle Aktionen.
func run(_ g: inout GestureRecognizer, _ steps: [(Double, [TouchContact])]) -> [GestureAction] {
    steps.flatMap { g.update(contacts: $0.1, time: $0.0) }
}

func leftClick(_ x: Double, _ y: Double, _ n: Int = 1) -> [GestureAction] {
    [.buttonDown(.left, x: x, y: y, clickCount: n), .buttonUp(.left, x: x, y: y, clickCount: n)]
}

func rightClick(_ x: Double, _ y: Double) -> [GestureAction] {
    [.buttonDown(.right, x: x, y: y, clickCount: 1), .buttonUp(.right, x: x, y: y, clickCount: 1)]
}

@Suite struct GestureRecognizerDragAndClickTests {
    @Test func dragPressesAtStartAndReleasesAtEnd() {
        var g = GestureRecognizer()
        #expect(g.update(contacts: [c(0, 0.2, 0.2)], time: 0) == [])
        #expect(g.update(contacts: [c(0, 0.3, 0.2)], time: 0.05) == [
            .buttonDown(.left, x: 0.2, y: 0.2, clickCount: 1), .drag(x: 0.3, y: 0.2),
        ])
        #expect(g.update(contacts: [c(0, 0.4, 0.2)], time: 0.1) == [.drag(x: 0.4, y: 0.2)])
        #expect(g.update(contacts: [], time: 0.15) == [.buttonUp(.left, x: 0.4, y: 0.2, clickCount: 1)])
    }

    @Test func slowDragBeyondLongPressTimeIsStillADrag() {
        var g = GestureRecognizer()
        let actions = run(&g, [(0, [c(0, 0.2, 0.2)]), (0.1, [c(0, 0.3, 0.2)]), (0.9, [c(0, 0.5, 0.2)]), (1.0, [])])
        #expect(actions == [
            .buttonDown(.left, x: 0.2, y: 0.2, clickCount: 1), .drag(x: 0.3, y: 0.2),
            .drag(x: 0.5, y: 0.2), .buttonUp(.left, x: 0.5, y: 0.2, clickCount: 1),
        ])
    }

    @Test func longPressRightClicksOnceViaTick() {
        var g = GestureRecognizer()
        _ = g.update(contacts: [c(0, 0.5, 0.5)], time: 0)
        #expect(g.tick(time: 0.5) == [])
        #expect(g.tick(time: 0.61) == rightClick(0.5, 0.5))
        #expect(g.tick(time: 0.7) == [])
        #expect(g.update(contacts: [c(0, 0.8, 0.8)], time: 0.8) == [])
        #expect(g.update(contacts: [], time: 0.9) == [])
    }

    @Test func longPressViaUpdateWithoutTick() {
        var g = GestureRecognizer()
        let actions = run(&g, [(0, [c(0, 0.5, 0.5)]), (0.7, [c(0, 0.5, 0.5)]), (0.8, [])])
        #expect(actions == rightClick(0.5, 0.5))
    }

    @Test func twoFingerTapRightClicksAtFirstFinger() {
        var g = GestureRecognizer()
        let actions = run(&g, [(0, [c(0, 0.3, 0.3), c(1, 0.5, 0.3)]), (0.1, [])])
        #expect(actions == rightClick(0.3, 0.3))
    }

    @Test func secondFingerArrivingLateDoesNotLeftClick() {
        var g = GestureRecognizer()
        let actions = run(&g, [(0, [c(0, 0.3, 0.3)]), (0.03, [c(0, 0.3, 0.3), c(1, 0.5, 0.3)]),
                               (0.08, [c(1, 0.5, 0.3)]), (0.1, [])])
        #expect(actions == rightClick(0.3, 0.3))
    }

    @Test func twoFingersHeldTooLongDoNothing() {
        var g = GestureRecognizer()
        let actions = run(&g, [(0, [c(0, 0.3, 0.3), c(1, 0.5, 0.3)]), (0.9, [])])
        #expect(actions == [])
    }

    @Test func doubleTapUsesFirstPositionAndClickCountTwo() {
        var g = GestureRecognizer()
        let actions = run(&g, [(0, [c(0, 0.5, 0.5)]), (0.05, []), (0.2, [c(0, 0.52, 0.51)]), (0.25, [])])
        #expect(actions == leftClick(0.5, 0.5) + leftClick(0.5, 0.5, 2))
    }

    @Test func tapsTooFarApartAreTwoSingleClicks() {
        var g = GestureRecognizer()
        let actions = run(&g, [(0, [c(0, 0.2, 0.5)]), (0.05, []), (0.2, [c(0, 0.8, 0.5)]), (0.25, [])])
        #expect(actions == leftClick(0.2, 0.5) + leftClick(0.8, 0.5))
    }

    @Test func tapsTooFarInTimeAreTwoSingleClicks() {
        var g = GestureRecognizer()
        let actions = run(&g, [(0, [c(0, 0.5, 0.5)]), (0.05, []), (1.0, [c(0, 0.5, 0.5)]), (1.05, [])])
        #expect(actions == leftClick(0.5, 0.5) + [.sequenceEnded] + leftClick(0.5, 0.5))
    }

    @Test func tripleTapThirdCountsAsOne() {
        var g = GestureRecognizer()
        let actions = run(&g, [(0, [c(0, 0.5, 0.5)]), (0.05, []), (0.2, [c(0, 0.5, 0.5)]), (0.25, []),
                               (0.4, [c(0, 0.5, 0.5)]), (0.45, [])])
        #expect(actions == leftClick(0.5, 0.5) + leftClick(0.5, 0.5, 2) + leftClick(0.5, 0.5))
    }

    @Test func secondFingerDuringDragReleasesButton() {
        var g = GestureRecognizer()
        let actions = run(&g, [(0, [c(0, 0.2, 0.2)]), (0.05, [c(0, 0.4, 0.2)]),
                               (0.1, [c(0, 0.45, 0.2), c(1, 0.7, 0.7)]), (0.15, [c(1, 0.9, 0.9)]), (0.2, [])])
        #expect(actions == [
            .buttonDown(.left, x: 0.2, y: 0.2, clickCount: 1), .drag(x: 0.4, y: 0.2),
            .buttonUp(.left, x: 0.4, y: 0.2, clickCount: 1),
        ])
    }

    @Test func thirdFingerCancelsQuietly() {
        var g = GestureRecognizer()
        let actions = run(&g, [(0, [c(0, 0.3, 0.3), c(1, 0.5, 0.3)]),
                               (0.05, [c(0, 0.3, 0.3), c(1, 0.5, 0.3), c(2, 0.7, 0.3)]), (0.1, [])])
        #expect(actions == [])
    }

    @Test func cancelDuringDragReleasesButton() {
        var g = GestureRecognizer()
        _ = run(&g, [(0, [c(0, 0.2, 0.2)]), (0.05, [c(0, 0.4, 0.2)])])
        #expect(g.cancel() == [.buttonUp(.left, x: 0.4, y: 0.2, clickCount: 1)])
        #expect(g.isIdle)
    }

    @Test func sequenceEndedOnceAfterDrag() {
        var g = GestureRecognizer()
        _ = run(&g, [(0, [c(0, 0.2, 0.2)]), (0.05, [c(0, 0.4, 0.2)]), (0.1, [])])
        #expect(g.tick(time: 0.2) == [])
        #expect(g.tick(time: 0.5) == [.sequenceEnded])
        #expect(g.tick(time: 0.9) == [])
    }
}

@Suite struct GestureRecognizerScrollTests {
    func two(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> [TouchContact] {
        [c(0, x0, y0), c(1, x1, y1)]
    }

    /// Vergleicht mit Toleranz, weil Scroll-Deltas Differenzen von Gleitkommazahlen sind.
    func expectScroll(_ action: GestureAction?, dx: Double, dy: Double, x: Double, y: Double) {
        guard case .scroll(let adx, let ady, let ax, let ay) = action else {
            Issue.record("kein scroll: \(String(describing: action))")
            return
        }
        #expect(abs(adx - dx) < 1e-9 && abs(ady - dy) < 1e-9 && abs(ax - x) < 1e-9 && abs(ay - y) < 1e-9)
    }

    @Test func twoFingerMoveScrollsByMidpointDelta() {
        var g = GestureRecognizer()
        #expect(g.update(contacts: two(0.4, 0.5, 0.6, 0.5), time: 0) == [])
        let first = g.update(contacts: two(0.4, 0.6, 0.6, 0.6), time: 0.05)
        #expect(first.count == 1)
        expectScroll(first.first, dx: 0, dy: 0.1, x: 0.5, y: 0.5)
        let second = g.update(contacts: two(0.4, 0.65, 0.6, 0.65), time: 0.1)
        #expect(second.count == 1)
        expectScroll(second.first, dx: 0, dy: 0.05, x: 0.5, y: 0.5)
    }

    @Test func horizontalScroll() {
        var g = GestureRecognizer()
        _ = g.update(contacts: two(0.4, 0.5, 0.6, 0.5), time: 0)
        let actions = g.update(contacts: two(0.3, 0.5, 0.5, 0.5), time: 0.05)
        #expect(actions.count == 1)
        expectScroll(actions.first, dx: -0.1, dy: 0, x: 0.5, y: 0.5)
    }

    @Test func scrollStartsWhenSecondFingerArrivesLate() {
        var g = GestureRecognizer()
        _ = g.update(contacts: [c(0, 0.4, 0.5)], time: 0)
        _ = g.update(contacts: two(0.4, 0.5, 0.6, 0.5), time: 0.03)
        let actions = g.update(contacts: two(0.4, 0.7, 0.6, 0.7), time: 0.08)
        #expect(actions.count == 1)
        expectScroll(actions.first, dx: 0, dy: 0.2, x: 0.5, y: 0.5)
    }

    @Test func scrollNeverPressesAButton() {
        var g = GestureRecognizer()
        let actions = run(&g, [(0, two(0.4, 0.5, 0.6, 0.5)), (0.05, two(0.4, 0.7, 0.6, 0.7)),
                               (0.9, two(0.4, 0.2, 0.6, 0.2)), (1.0, [])])
        #expect(actions.count == 2)
        #expect(actions.allSatisfy { if case .scroll = $0 { true } else { false } })
    }

    @Test func liftingOneFingerDuringScrollStopsWithoutJumpOrClick() {
        var g = GestureRecognizer()
        _ = run(&g, [(0, two(0.4, 0.5, 0.6, 0.5)), (0.05, two(0.4, 0.7, 0.6, 0.7))])
        let rest = run(&g, [(0.1, [c(1, 0.6, 0.7)]), (0.15, [c(1, 0.9, 0.1)]), (0.2, [])])
        #expect(rest == [])
    }

    @Test func scrollDoesNotBecomeTwoFingerTap() {
        var g = GestureRecognizer()
        _ = run(&g, [(0, two(0.4, 0.5, 0.6, 0.5)), (0.05, two(0.4, 0.7, 0.6, 0.7))])
        #expect(g.update(contacts: [], time: 0.1) == [])
    }

    @Test func sequenceEndedOnceAfterScroll() {
        var g = GestureRecognizer()
        _ = run(&g, [(0, two(0.4, 0.5, 0.6, 0.5)), (0.05, two(0.4, 0.7, 0.6, 0.7)), (0.1, [])])
        #expect(g.tick(time: 0.2) == [])
        #expect(g.tick(time: 0.5) == [.sequenceEnded])
        #expect(g.tick(time: 0.9) == [])
    }
}
