import CoreGraphics
import Testing
@testable import TapTouchCore

final class FakeSurfaceEnvironment: SurfaceEnvironment {
    var tapDisplayBounds: CGRect? = CGRect(x: -800, y: 0, width: 800, height: 500)
    var pointerScreens = [CGRect(x: 0, y: 0, width: 1728, height: 1117)]
    var isPhysicalButtonDown = false
    var pointerLocation = CGPoint(x: 500, y: 300)
    var performed: [PointerEvent] = []
    var keyEvents: [KeyEvent] = []

    func perform(_ event: PointerEvent) {
        performed.append(event)
        if case .move(let point) = event { pointerLocation = point }
    }

    func perform(_ event: KeyEvent) {
        keyEvents.append(event)
    }

    var controlEvents: [ControlEvent] = []
    var dashTiles: [Int] = []

    func triggerDashTile(_ index: Int) {
        dashTiles.append(index)
    }

    var dashMoves: [[Int]] = []

    func moveDashTile(from: Int, to: Int) {
        dashMoves.append([from, to])
    }

    func perform(_ event: ControlEvent) {
        controlEvents.append(event)
    }

    var moves: [CGPoint] {
        performed.compactMap { if case .move(let point) = $0 { point } else { nil } }
    }
}

let home = CGPoint(x: 500, y: 300)
let homeClick: [PointerEvent] = [.buttonDown(.left, at: home, clickCount: 1), .buttonUp(.left, at: home, clickCount: 1)]

@Suite struct SurfaceControllerTests {
    let env = FakeSurfaceEnvironment()
    let controller: SurfaceController
    var changes = 0

    init() {
        controller = SurfaceController(environment: env)
        controller.screenPipeline.returnsPointer = false
    }

    func tap(_ x: Double, _ y: Double, at time: Double = 0) {
        controller.handle(contacts: [c(0, x, y)], time: time)
        controller.handle(contacts: [], time: time + 0.05)
    }

    @Test func fingerMovementMovesPointerOnMainScreen() {
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0)
        controller.handle(contacts: [c(0, 0.52, 0.5)], time: 0.01)
        #expect(env.performed.count == 1)
        #expect(env.moves.count == 1)
        #expect(env.moves.first.map { $0.x > 500 && $0.y == 300 } == true)
    }

    @Test func pointerNeverEntersTapDisplay() {
        env.pointerLocation = CGPoint(x: 20, y: 300)
        controller.handle(contacts: [c(0, 0.9, 0.5)], time: 0)
        for step in 1...8 {
            controller.handle(contacts: [c(0, 0.9 - Double(step) * 0.1, 0.5)], time: Double(step) * 0.01)
        }
        #expect(env.moves.count == 8)
        #expect(env.moves.allSatisfy { $0.x >= 0 })
        #expect(env.moves.last == CGPoint(x: 0, y: 300))
    }

    @Test func tapClicksAtPointerLocation() {
        tap(0.5, 0.5)
        #expect(env.performed == homeClick)
    }

    @Test func tabTapSwitchesMode() {
        var notified = 0
        controller.onChange = { notified += 1 }
        tap(0.3, 0.95)
        #expect(controller.mode == .keyboard)
        #expect(notified >= 1)
    }

    @Test func tabTapDoesNotMoveOrClick() {
        tap(0.3, 0.95)
        #expect(env.performed == [])
    }

    @Test func pressedRegionFollowsTheFinger() {
        controller.handle(contacts: [c(0, 0.3, 0.95)], time: 0)
        #expect(controller.pressedRegion == .tab(.keyboard))
        controller.handle(contacts: [], time: 0.05)
        #expect(controller.pressedRegion == nil)
    }

    @Test func placeholderModesIgnoreContentTouches() {
        controller.setMode(.keys)
        tap(0.5, 0.5)
        controller.handle(contacts: [c(0, 0.2, 0.5)], time: 1)
        controller.handle(contacts: [c(0, 0.6, 0.5)], time: 1.01)
        controller.handle(contacts: [], time: 1.02)
        #expect(env.performed == [])
    }

    @Test func restingFingerSurvivesModeSwitchSilently() {
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0)
        controller.handle(contacts: [c(0, 0.5, 0.5), c(1, 0.3, 0.95)], time: 0.3)
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0.35)
        #expect(controller.mode == .keyboard)
        controller.handle(contacts: [c(0, 0.7, 0.5)], time: 0.4)
        controller.handle(contacts: [], time: 0.45)
        #expect(env.performed == [])
    }

    @Test func restingFingerIsStillSilentAfterSwitchingBack() {
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0)
        controller.handle(contacts: [c(0, 0.5, 0.5), c(1, 0.1, 0.95)], time: 0.3)   // Tab „Touchpad“: gleiche Ansicht
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0.35)
        controller.setMode(.keys)
        controller.setMode(.touchpad)
        controller.handle(contacts: [c(0, 0.7, 0.5)], time: 0.4)
        #expect(env.performed == [])
    }

    @Test func physicalButtonHeldIgnoresTouchpadTouch() {
        env.isPhysicalButtonDown = true
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0)
        env.isPhysicalButtonDown = false
        controller.handle(contacts: [c(0, 0.7, 0.5)], time: 0.01)
        controller.handle(contacts: [], time: 0.02)
        #expect(env.performed == [])
    }

    @Test func disabledControllerDoesNothing() {
        controller.isEnabled = false
        tap(0.5, 0.5)
        tap(0.3, 0.95, at: 1)
        #expect(env.performed == [])
        #expect(controller.mode == .touchpad)
    }

    @Test func noTapDisplayDoesNothing() {
        env.tapDisplayBounds = nil
        tap(0.5, 0.5)
        tap(0.3, 0.95, at: 1)
        #expect(env.performed == [])
        #expect(controller.mode == .touchpad)
    }

    @Test func irregularPacketTimingProducesFiniteMoves() {
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 1)
        controller.handle(contacts: [c(0, 0.6, 0.5)], time: 1)
        controller.handle(contacts: [c(0, 0.7, 0.5)], time: 1)
        controller.handle(contacts: [c(0, 0.8, 0.6)], time: 11)
        #expect(env.moves.count == 3)
        #expect(env.moves.allSatisfy { $0.x.isFinite && $0.y.isFinite && env.pointerScreens[0].contains($0) })
    }

    @Test func noOtherScreenFallsBackToScreenMode() {
        env.pointerScreens = []
        #expect(controller.effectiveMode == .screen)
        tap(0.5, 0.5)
        #expect(env.performed == centerClick)
    }

    @Test func setModeToSameModeDoesNotNotify() {
        var notified = 0
        controller.onChange = { notified += 1 }
        controller.setMode(.touchpad)
        #expect(notified == 0)
    }
}

@Suite struct SurfaceControllerScreenAndCancelTests {
    let env = FakeSurfaceEnvironment()
    let controller: SurfaceController

    init() {
        controller = SurfaceController(environment: env)
        controller.screenPipeline.returnsPointer = false
    }

    func tap(_ x: Double, _ y: Double, at time: Double = 0) {
        controller.handle(contacts: [c(0, x, y)], time: time)
        controller.handle(contacts: [], time: time + 0.05)
    }

    /// Tippen-und-Ziehen im Touchpad: danach ist die linke Taste gedrückt.
    func startTouchpadDrag() {
        tap(0.5, 0.5)
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0.2)
        controller.handle(contacts: [c(0, 0.55, 0.5)], time: 0.25)
    }

    /// Ziehen auf dem Tap-Bildschirm in der Ansicht „Bild“.
    func startScreenDrag() {
        controller.setMode(.screen)
        controller.handle(contacts: [c(0, 0.25, 0.5)], time: 0)
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0.05)
    }

    var lastIsLeftButtonUp: Bool {
        if case .buttonUp(.left, _, _) = env.performed.last { true } else { false }
    }

    @Test func screenModeTouchClicksOnTapDisplayLikeBefore() {
        controller.setMode(.screen)
        tap(0.5, 0.5)
        #expect(env.performed == centerClick)
    }

    @Test func backButtonReturnsToLastSurfaceMode() {
        controller.setMode(.keys)
        controller.setMode(.screen)
        tap(0.97, 0.95)
        #expect(controller.mode == .keys)
    }

    @Test func showSurfaceDefaultsToTouchpad() {
        let fresh = SurfaceController(environment: env, mode: .screen)
        fresh.showSurface()
        #expect(fresh.mode == .touchpad)
    }

    @Test func backButtonTapDoesNotClickOnTapDisplay() {
        controller.setMode(.screen)
        tap(0.97, 0.95)
        controller.tick(time: 1)
        #expect(env.performed == [])
    }

    @Test func touchpadDragMovesWithButtonHeld() {
        startTouchpadDrag()
        controller.handle(contacts: [], time: 0.3)
        let tail = Array(env.performed.dropFirst(2))   // nach dem ersten Klick
        #expect(tail.count == 3)
        if tail.count == 3 {
            #expect(tail[0] == .buttonDown(.left, at: home, clickCount: 1))
            if case .move = tail[1] {} else { Issue.record("erwartet move, war \(tail[1])") }
            if case .buttonUp(.left, _, 1) = tail[2] {} else { Issue.record("erwartet buttonUp, war \(tail[2])") }
        }
    }

    @Test func modeSwitchDuringTouchpadDragReleasesButton() {
        startTouchpadDrag()
        controller.setMode(.keys)
        #expect(lastIsLeftButtonUp)
        let count = env.performed.count
        controller.handle(contacts: [c(0, 0.7, 0.5)], time: 0.3)
        controller.handle(contacts: [], time: 0.35)
        #expect(env.performed.count == count)
    }

    @Test func modeSwitchDuringScreenDragReleasesButton() {
        startScreenDrag()
        controller.showSurface()
        #expect(lastIsLeftButtonUp)
        let count = env.performed.count
        controller.handle(contacts: [c(0, 0.6, 0.5)], time: 0.1)
        controller.handle(contacts: [], time: 0.15)
        controller.tick(time: 1)
        #expect(env.performed.count == count)
    }

    @Test func disablingDuringDragReleasesButton() {
        startTouchpadDrag()
        controller.isEnabled = false
        #expect(lastIsLeftButtonUp)
    }

    @Test func deviceDisconnectDuringDragReleasesAndRecovers() {
        startTouchpadDrag()
        controller.deviceDisconnected()
        #expect(lastIsLeftButtonUp)
        env.performed.removeAll()
        tap(0.5, 0.5, at: 5)
        #expect(env.performed.count == 2)
        if case .buttonDown(.left, _, 1) = env.performed.first {} else { Issue.record("kein Klick nach dem Anstecken") }
    }

    @Test func tapDisplayVanishingDuringDragReleasesButton() {
        startTouchpadDrag()
        env.tapDisplayBounds = nil
        controller.handle(contacts: [c(0, 0.6, 0.5)], time: 0.3)
        #expect(lastIsLeftButtonUp)
        let count = env.performed.count
        controller.handle(contacts: [c(0, 0.7, 0.5)], time: 0.35)
        controller.handle(contacts: [], time: 0.4)
        #expect(env.performed.count == count)
    }

    @Test func touchpadScrollSendsWholePointsAndKeepsRemainder() {
        func two(_ y: Double) -> [TouchContact] { [c(0, 0.4, y), c(1, 0.6, y)] }
        controller.handle(contacts: two(0.5), time: 0)
        controller.handle(contacts: two(0.54), time: 0.01)                 // 0,04 × 136 mm × 2,5 = 13,6 Punkte
        for step in 1...5 {                                                 // je 0,001 × 136 × 2,5 = 0,34 Punkte
            controller.handle(contacts: two(0.54 + Double(step) * 0.001), time: 0.01 + Double(step) * 0.01)
        }
        let deltas = env.performed.compactMap { if case .scroll(let delta, _) = $0 { delta } else { nil } }
        #expect(deltas.allSatisfy { $0.dy == $0.dy.rounded() && $0.dx == 0 })
        #expect(deltas.reduce(0) { $0 + $1.dy } == 15)                      // 13,6 + 5 × 0,34 = 15,3
        #expect(env.performed.allSatisfy { if case .scroll(_, let at) = $0 { at == home } else { false } })
    }
}

@Suite struct SurfaceControllerReviewFixTests {
    let env = FakeSurfaceEnvironment()
    let controller: SurfaceController

    init() {
        controller = SurfaceController(environment: env)
        controller.screenPipeline.returnsPointer = false
    }

    var lastIsLeftButtonUp: Bool {
        if case .buttonUp(.left, _, _) = env.performed.last { true } else { false }
    }

    @Test func slowCreepOverTheThresholdDoesNotJump() {
        // 0,217 mm je 10 ms = 21,7 mm/s: langsam. Der erste Schritt trägt ca. 3,5 mm.
        for step in 0...15 {
            controller.handle(contacts: [c(0, 0.5 + Double(step) * 0.001, 0.5)], time: Double(step) * 0.01)
        }
        #expect(env.moves.count == 1)
        let jump = (env.moves.first?.x ?? 0) - 500
        #expect(jump > 8 && jump < 10)          // ca. 3,5 mm × 2,6 Punkte je mm, nicht × 8
    }

    @Test func fastFlickStillAccelerates() {
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0)
        controller.handle(contacts: [c(0, 0.55, 0.5)], time: 0.01)      // 10,85 mm in 10 ms
        #expect(((env.moves.first?.x ?? 0) - 500) > 80)
    }

    @Test func losingTheOtherDisplayDuringTouchpadDragReleasesButton() {
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0)
        controller.handle(contacts: [], time: 0.05)
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0.2)
        controller.handle(contacts: [c(0, 0.55, 0.5)], time: 0.25)      // Ziehen läuft
        env.pointerScreens = []
        controller.handle(contacts: [c(0, 0.6, 0.5)], time: 0.3)
        #expect(lastIsLeftButtonUp)
        let count = env.performed.count
        controller.handle(contacts: [c(0, 0.7, 0.5)], time: 0.35)       // derselbe Finger tut nichts mehr
        controller.handle(contacts: [], time: 0.4)
        controller.tick(time: 1)
        #expect(env.performed.count == count)
    }

    @Test func gainingAnotherDisplayDuringScreenDragReleasesButton() {
        env.pointerScreens = []                                          // Tap ist der einzige Bildschirm
        controller.handle(contacts: [c(0, 0.25, 0.5)], time: 0)
        controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0.05)       // Ziehen auf dem Tap läuft
        env.pointerScreens = [CGRect(x: 0, y: 0, width: 1728, height: 1117)]
        controller.handle(contacts: [c(0, 0.6, 0.5)], time: 0.1)
        #expect(lastIsLeftButtonUp)
        let count = env.performed.count
        controller.handle(contacts: [c(0, 0.7, 0.5)], time: 0.15)
        controller.handle(contacts: [], time: 0.2)
        #expect(env.performed.count == count)
    }
}

@Suite struct SurfaceControllerKeyboardTests {
    let env = FakeSurfaceEnvironment()
    let controller: SurfaceController

    init() {
        controller = SurfaceController(environment: env, mode: .keyboard)
    }

    func type(_ code: UInt16, at time: Double = 0) {
        controller.handle(contacts: [finger(0, on: code)], time: time)
        controller.handle(contacts: [], time: time + 0.05)
    }

    @Test func keyboardModeTypes() {
        type(12)
        #expect(env.keyEvents == [down(12), up(12)])
        #expect(env.performed == [])
    }

    @Test func otherModesDoNotType() {
        for mode in [SurfaceMode.touchpad, .keys, .dashboards] {
            controller.setMode(mode)
            type(12)
        }
        #expect(env.keyEvents == [])
    }

    @Test func tapBesideTheCapsuleDoesNotSwitchView() {
        controller.handle(contacts: [c(0, 0.005, 0.95)], time: 0)
        controller.handle(contacts: [], time: 0.05)
        #expect(controller.mode == .keyboard)
    }

    @Test func capsuleTapWithNoKeyHeldSwitchesView() {
        controller.handle(contacts: [c(0, 0.1, 0.95)], time: 0)
        controller.handle(contacts: [], time: 0.05)
        #expect(controller.mode == .touchpad)
    }

    @Test func capsuleTapWhileKeyHeldDoesNotSwitchView() {
        controller.handle(contacts: [finger(0, on: 12)], time: 0)
        controller.handle(contacts: [finger(0, on: 12), c(1, 0.1, 0.95)], time: 0.05)
        controller.handle(contacts: [c(1, 0.1, 0.95)], time: 0.1)      // q losgelassen, Leisten-Finger liegt noch
        controller.handle(contacts: [], time: 0.15)
        #expect(controller.mode == .keyboard)
        #expect(env.keyEvents == [down(12), up(12)])
    }

    @Test func barFingerThatLandedBeforeAKeyPressDoesNotSwitchView() {
        controller.handle(contacts: [c(1, 0.1, 0.95)], time: 0)
        controller.handle(contacts: [c(1, 0.1, 0.95), finger(0, on: 12)], time: 0.05)
        controller.handle(contacts: [finger(0, on: 12)], time: 0.1)
        controller.handle(contacts: [], time: 0.15)
        #expect(controller.mode == .keyboard)
    }

    @Test func switchingViewReleasesHeldKeys() {
        controller.handle(contacts: [finger(0, on: 12)], time: 0)
        controller.setMode(.touchpad)
        #expect(env.keyEvents == [down(12), up(12)])
        controller.handle(contacts: [finger(0, on: 12)], time: 0.1)
        controller.handle(contacts: [], time: 0.15)
        #expect(env.keyEvents.count == 2)
        #expect(env.performed == [])
    }

    @Test func disablingReleasesHeldKeys() {
        controller.handle(contacts: [finger(0, on: 12)], time: 0)
        controller.isEnabled = false
        #expect(env.keyEvents == [down(12), up(12)])
    }

    @Test func disconnectReleasesHeldKeysAndRecovers() {
        controller.handle(contacts: [finger(0, on: 12)], time: 0)
        controller.deviceDisconnected()
        #expect(env.keyEvents == [down(12), up(12)])
        type(13, at: 5)
        #expect(env.keyEvents == [down(12), up(12), down(13), up(13)])
    }

    @Test func tapDisplayVanishingReleasesHeldKeys() {
        controller.handle(contacts: [finger(0, on: 12)], time: 0)
        env.tapDisplayBounds = nil
        controller.handle(contacts: [finger(0, on: 12)], time: 0.05)
        #expect(env.keyEvents == [down(12), up(12)])
        controller.handle(contacts: [], time: 0.1)
        #expect(env.keyEvents.count == 2)
    }

    @Test func disabledOrNoDisplayDoesNotType() {
        controller.isEnabled = false
        type(12)
        controller.isEnabled = true
        env.tapDisplayBounds = nil
        type(12, at: 1)
        #expect(env.keyEvents == [])
    }

    @Test func physicalMouseButtonDoesNotBlockTyping() {
        env.isPhysicalButtonDown = true
        type(12)
        #expect(env.keyEvents == [down(12), up(12)])
    }

    @Test func keyChangesNotify() {
        var notified = 0
        controller.onChange = { notified += 1 }
        controller.handle(contacts: [finger(0, on: 12)], time: 0)
        #expect(notified == 1)
        #expect(controller.keyboard.pressedKeyIDs == [keyID(12)])
        controller.handle(contacts: [finger(0, on: 12)], time: 0.02)
        #expect(notified == 1)
        controller.handle(contacts: [], time: 0.05)
        #expect(notified == 2)
    }
}

/// Nach einem Abbruch mit aufliegendem Finger darf der nächste Tastendruck nicht verschluckt werden.
@Suite struct SurfaceControllerKeyboardRecoveryTests {
    let env = FakeSurfaceEnvironment()
    let controller: SurfaceController

    init() {
        controller = SurfaceController(environment: env, mode: .keyboard)
    }

    func expectNextKeystrokeWorks(at time: Double) {
        env.keyEvents.removeAll()
        controller.handle(contacts: [finger(0, on: 13)], time: time)
        controller.handle(contacts: [], time: time + 0.05)
        #expect(env.keyEvents == [down(13), up(13)])
    }

    @Test func afterTheTapDisplayChangedDuringAPress() {
        controller.handle(contacts: [finger(0, on: 12)], time: 0)
        env.tapDisplayBounds = CGRect(x: 1728, y: 0, width: 800, height: 500)
        controller.handle(contacts: [finger(0, on: 12)], time: 0.05)
        controller.handle(contacts: [], time: 0.1)
        expectNextKeystrokeWorks(at: 1)
    }

    @Test func afterTouchWasSwitchedOffAndOnWithAFingerDown() {
        controller.handle(contacts: [finger(0, on: 12)], time: 0)
        controller.isEnabled = false
        controller.isEnabled = true
        controller.handle(contacts: [], time: 0.1)
        expectNextKeystrokeWorks(at: 1)
    }

    @Test func afterSwitchingAwayAndBackWithAFingerDown() {
        controller.handle(contacts: [finger(0, on: 12)], time: 0)
        controller.setMode(.touchpad)
        controller.handle(contacts: [], time: 0.1)
        controller.setMode(.keyboard)
        expectNextKeystrokeWorks(at: 1)
    }

    @Test func afterAThumbRestedBesideTheCapsuleDuringATabTap() {
        controller.handle(contacts: [c(0, 0.005, 0.95)], time: 0)                        // Daumen neben der Kapsel: Inhaltsfläche, keine Taste
        controller.handle(contacts: [c(0, 0.005, 0.95), c(1, 0.1, 0.95)], time: 0.05)    // Tab „Touchpad“ antippen
        controller.handle(contacts: [c(0, 0.005, 0.95)], time: 0.1)
        #expect(controller.mode == .touchpad)
        controller.handle(contacts: [], time: 0.15)
        controller.setMode(.keyboard)
        expectNextKeystrokeWorks(at: 1)
    }

    @Test func repeatsReachTheSystemAndStopOnModeChange() {
        controller.handle(contacts: [finger(0, on: 51)], time: 0)
        #expect(controller.needsTicks)
        controller.tick(time: 0.5)
        #expect(env.keyEvents == [down(51), down(51, isRepeat: true)])
        controller.setMode(.touchpad)
        #expect(controller.needsTicks == false)
        let count = env.keyEvents.count
        controller.tick(time: 2)
        #expect(env.keyEvents.count == count)
    }
}

@Suite struct SurfaceControllerControlsTests {
    let env = FakeSurfaceEnvironment()
    let controller: SurfaceController

    init() {
        controller = SurfaceController(environment: env, mode: .keys)
    }

    func tap(_ element: ControlElement, at time: Double = 0) {
        controller.handle(contacts: [on(element)], time: time)
        controller.handle(contacts: [], time: time + 0.05)
    }

    @Test func tileTapReachesTheEnvironment() {
        tap(.tile(0))
        #expect(env.controlEvents == [.tileTriggered(0)])
        #expect(env.keyEvents == [] && env.performed == [])
    }

    @Test func volumeDragReachesTheEnvironment() {
        controller.handle(contacts: [c(0, 0.13, 0.1)], time: 0)
        controller.handle(contacts: [c(0, 0.5, 0.1)], time: 0.05)
        #expect(env.controlEvents == [.volumeChanged(0), .volumeChanged(1)])
    }

    @Test func otherModesDoNotControl() {
        for mode in [SurfaceMode.touchpad, .keyboard, .dashboards] {
            controller.setMode(mode)
            tap(.tile(0))
        }
        #expect(env.controlEvents == [])
    }

    @Test func switchingViewWithFingerOnTileDoesNotTrigger() {
        controller.handle(contacts: [on(.tile(0))], time: 0)
        controller.setMode(.touchpad)
        controller.handle(contacts: [], time: 0.05)
        controller.setMode(.keys)
        #expect(env.controlEvents == [])
        tap(.tile(1), at: 1)
        #expect(env.controlEvents == [.tileTriggered(1)])
    }

    @Test func brightnessRepeatsViaTick() {
        controller.handle(contacts: [on(.media(.brightnessUp))], time: 0)
        #expect(controller.needsTicks)
        controller.tick(time: 0.5)
        #expect(env.controlEvents == [.mediaKey(.brightnessUp), .mediaKey(.brightnessUp)])
    }

    @Test func disablingStopsBrightnessRepeat() {
        controller.handle(contacts: [on(.media(.brightnessUp))], time: 0)
        controller.isEnabled = false
        #expect(controller.needsTicks == false)
        controller.tick(time: 2)
        #expect(env.controlEvents == [.mediaKey(.brightnessUp)])
    }

    @Test func disconnectThenTapWorksAgain() {
        controller.handle(contacts: [on(.tile(0))], time: 0)
        controller.deviceDisconnected()
        tap(.tile(2), at: 5)
        #expect(env.controlEvents == [.tileTriggered(2)])
    }

    @Test func tapDisplayVanishingDiscardsTheTouch() {
        controller.handle(contacts: [on(.tile(0))], time: 0)
        env.tapDisplayBounds = nil
        controller.handle(contacts: [on(.tile(0))], time: 0.02)
        controller.handle(contacts: [], time: 0.05)
        #expect(env.controlEvents == [])
    }

    @Test func tileCountLimitsTiles() {
        controller.setControlTileCount(2)
        tap(.tile(5))
        tap(.tile(1), at: 1)
        #expect(env.controlEvents == [.tileTriggered(1)])
    }

    @Test func pressedChangesNotify() {
        var notified = 0
        controller.onChange = { notified += 1 }
        controller.handle(contacts: [on(.tile(0))], time: 0)
        #expect(notified == 1)
        #expect(controller.controls.pressed == [.tile(0)])
        controller.handle(contacts: [], time: 0.05)
        #expect(notified == 2)
    }

    @Test func aTileHeldTooLongDropsItsHighlightViaTick() {
        var notified = 0
        controller.handle(contacts: [on(.tile(0))], time: 0)
        controller.onChange = { notified += 1 }
        controller.tick(time: 0.9)
        #expect(notified == 1)
        #expect(controller.controls.pressed.isEmpty)
    }
}

/// Solange der Mac gesperrt ist, darf das Tap nichts auslösen.
@Suite struct SurfaceControllerLockTests {
    let env = FakeSurfaceEnvironment()

    func everythingPerformed() -> Int {
        env.performed.count + env.keyEvents.count + env.controlEvents.count
    }

    @Test func lockedControlsTriggerNothing() {
        let controller = SurfaceController(environment: env, mode: .keys)
        controller.isLocked = true
        for element in [ControlElement.tile(0), .mute, .volume, .media(.playPause), .media(.brightnessUp)] {
            controller.handle(contacts: [on(element)], time: 0)
            controller.tick(time: 0.7)
            controller.handle(contacts: [], time: 0.75)
        }
        #expect(everythingPerformed() == 0)
        #expect(controller.controls.pressed.isEmpty)
    }

    @Test func lockedTouchpadKeyboardAndScreenDoNothing() {
        for mode in [SurfaceMode.touchpad, .keyboard, .screen] {
            let controller = SurfaceController(environment: env, mode: mode)
            controller.isLocked = true
            controller.handle(contacts: [c(0, 0.5, 0.5)], time: 0)
            controller.handle(contacts: [c(0, 0.55, 0.5)], time: 0.02)
            controller.tick(time: 0.9)
            controller.handle(contacts: [], time: 1)
            controller.tick(time: 2)
        }
        #expect(everythingPerformed() == 0)
    }

    @Test func lockedBarDoesNotSwitchTheView() {
        let controller = SurfaceController(environment: env, mode: .touchpad)
        controller.isLocked = true
        let tab = SurfaceLayout(mode: .touchpad).frame(of: .tab(.keys))!
        controller.handle(contacts: [c(0, tab.midX, tab.midY)], time: 0)
        #expect(controller.pressedRegion == nil)
        controller.handle(contacts: [], time: 0.05)
        #expect(controller.mode == .touchpad)
    }

    @Test func lockingReleasesAHeldKey() {
        let controller = SurfaceController(environment: env, mode: .keyboard)
        controller.handle(contacts: [finger(0, on: 12)], time: 0)
        controller.isLocked = true
        #expect(env.keyEvents == [down(12), up(12)])
        #expect(!controller.needsTicks)
    }

    @Test func fingerFromBeforeTheLockDoesNothingAfterUnlocking() {
        let controller = SurfaceController(environment: env, mode: .keys)
        controller.handle(contacts: [on(.tile(0))], time: 0)
        controller.isLocked = true
        controller.isLocked = false
        controller.handle(contacts: [on(.tile(0))], time: 0.1)
        controller.handle(contacts: [], time: 0.2)
        #expect(env.controlEvents == [])
    }

    @Test func fingerSetDownWhileLockedDoesNothingAfterUnlocking() {
        let controller = SurfaceController(environment: env, mode: .keys)
        controller.isLocked = true
        controller.handle(contacts: [on(.tile(0))], time: 0)
        controller.isLocked = false
        controller.handle(contacts: [on(.tile(0))], time: 0.1)
        controller.handle(contacts: [], time: 0.2)
        #expect(env.controlEvents == [])
    }

    @Test func worksAgainAfterUnlocking() {
        let controller = SurfaceController(environment: env, mode: .keys)
        controller.isLocked = true
        controller.handle(contacts: [on(.tile(0))], time: 0)
        controller.handle(contacts: [], time: 0.05)
        controller.isLocked = false
        controller.handle(contacts: [on(.tile(1))], time: 1)
        controller.handle(contacts: [], time: 1.05)
        #expect(env.controlEvents == [.tileTriggered(1)])
    }
}

/// Ein Finger mitten auf dieser Dash-Kachel.
func onDash(_ index: Int, id: Int = 0) -> TouchContact {
    let frame = ControlLayout.dash.frame(of: .tile(index))
    return TouchContact(id: id, x: frame.midX, y: frame.midY)
}

@Suite struct SurfaceControllerDashTests {
    let env = FakeSurfaceEnvironment()
    let controller: SurfaceController

    init() {
        controller = SurfaceController(environment: env, mode: .dashboards)
    }

    func tap(_ index: Int, at time: Double = 0, lasting: Double = 0.05) {
        controller.handle(contacts: [onDash(index)], time: time)
        controller.handle(contacts: [], time: time + lasting)
    }

    @Test func dashTileTapReachesTheEnvironment() {
        tap(3)
        tap(19, at: 1)
        #expect(env.dashTiles == [3, 19])
        #expect(env.controlEvents == [] && env.keyEvents == [] && env.performed == [])
    }

    @Test func dashTileBeyondCountDoesNothing() {
        controller.setDashTileCount(2)
        tap(5)
        tap(1, at: 1)
        #expect(env.dashTiles == [1])
    }

    @Test func dashFollowsTheTileRules() {
        tap(0, lasting: 0.9)
        controller.handle(contacts: [onDash(1)], time: 2)
        controller.handle(contacts: [onDash(1), onDash(7, id: 1)], time: 2.05)
        controller.handle(contacts: [], time: 2.1)
        controller.handle(contacts: [onDash(2)], time: 3)
        controller.handle(contacts: [onDash(3)], time: 3.05)
        controller.handle(contacts: [], time: 3.1)
        #expect(env.dashTiles == [])
    }

    @Test func pressedDashTileIsReadableForDrawing() {
        var notified = 0
        controller.onChange = { notified += 1 }
        controller.handle(contacts: [onDash(4)], time: 0)
        #expect(controller.dash.pressed == [.tile(4)])
        #expect(notified == 1)
        controller.handle(contacts: [], time: 0.05)
        #expect(controller.dash.pressed.isEmpty && notified == 2)
    }

    @Test func longHoldDropsTheHighlightWithoutNewPackets() {
        controller.handle(contacts: [onDash(4)], time: 0)
        #expect(controller.needsTicks)
        controller.tick(time: 0.9)
        #expect(controller.dash.pressed.isEmpty && !controller.needsTicks)
    }

    @Test func listChangeUnderTheFingerCancelsTheTouch() {
        controller.handle(contacts: [onDash(0)], time: 0)
        controller.dashTilesChanged()
        #expect(controller.dash.pressed.isEmpty)
        controller.handle(contacts: [], time: 0.05)
        #expect(env.dashTiles == [])
        tap(0, at: 1)
        #expect(env.dashTiles == [0])
    }

    @Test func lockedDashTriggersNothing() {
        controller.isLocked = true
        tap(0)
        #expect(env.dashTiles == [])
    }

    @Test func leavingDashWithFingerDownTriggersNothing() {
        controller.handle(contacts: [onDash(0)], time: 0)
        controller.setMode(.touchpad)
        controller.handle(contacts: [], time: 0.05)
        controller.setMode(.dashboards)
        #expect(env.dashTiles == [] && env.performed == [])
        tap(0, at: 1)
        #expect(env.dashTiles == [0])
    }

    @Test func unpluggingForgetsDashFingers() {
        controller.handle(contacts: [onDash(0)], time: 0)
        controller.deviceDisconnected()
        #expect(controller.dash.pressed.isEmpty)
        tap(0, at: 1)
        #expect(env.dashTiles == [0])
    }

    @Test func touchOffWithFingerDownTriggersNothing() {
        controller.handle(contacts: [onDash(0)], time: 0)
        controller.isEnabled = false
        controller.handle(contacts: [], time: 0.05)
        #expect(env.dashTiles == [])
    }

    @Test func barStillWorksOnDash() {
        let tab = SurfaceLayout(mode: .dashboards).frame(of: .tab(.touchpad))!
        controller.handle(contacts: [c(0, tab.midX, tab.midY)], time: 0)
        controller.handle(contacts: [], time: 0.05)
        #expect(controller.mode == .touchpad && env.dashTiles == [])
    }

    @Test func otherViewsDoNotTriggerDashTiles() {
        for mode in [SurfaceMode.touchpad, .keys, .keyboard] {
            controller.setMode(mode)
            tap(0)
        }
        #expect(env.dashTiles == [])
    }
}

/// Kacheln am Tap verschieben, in Steuerung und Dash.
@Suite struct SurfaceControllerReorderTests {
    let env = FakeSurfaceEnvironment()

    func controls() -> SurfaceController { SurfaceController(environment: env, mode: .keys) }
    func dash() -> SurfaceController { SurfaceController(environment: env, mode: .dashboards) }

    /// Finger auf Kachel 0 der Steuerung, bis sie abgehoben ist, dann auf Kachel 3.
    func dragControlTile(_ controller: SurfaceController) {
        controller.handle(contacts: [on(.tile(0))], time: 0)
        controller.tick(time: 0.81)
        controller.handle(contacts: [on(.tile(3))], time: 1)
    }

    func dragDashTile(_ controller: SurfaceController) {
        controller.handle(contacts: [onDash(0)], time: 0)
        controller.tick(time: 0.81)
        controller.handle(contacts: [onDash(3)], time: 1)
    }

    @Test func controlTileMoveReachesTheEnvironment() {
        let controller = controls()
        dragControlTile(controller)
        #expect(controller.controls.drag?.target == 3)
        controller.handle(contacts: [], time: 1.1)
        #expect(env.controlEvents == [.tileMoved(from: 0, to: 3)])
        #expect(controller.controls.drag == nil)
    }

    @Test func dashTileMoveReachesTheEnvironment() {
        let controller = dash()
        dragDashTile(controller)
        controller.handle(contacts: [], time: 1.1)
        #expect(env.dashMoves == [[0, 3]])
        #expect(env.dashTiles == [] && env.controlEvents == [])
    }

    @Test func liftHappensByTimeAloneAndKeepsTicking() {
        let controller = controls()
        controller.handle(contacts: [on(.tile(0))], time: 0)
        #expect(controller.needsTicks)
        controller.tick(time: 0.81)
        #expect(controller.controls.drag?.from == 0)
    }

    @Test func dragNotifiesForDrawing() {
        for controller in [controls(), dash()] {
            var notified = 0
            controller.onChange = { notified += 1 }
            let isDash = controller.mode == .dashboards
            controller.handle(contacts: [isDash ? onDash(0) : on(.tile(0))], time: 0)
            let afterLanding = notified
            controller.tick(time: 0.81)
            #expect(notified > afterLanding)
            let afterLift = notified
            controller.handle(contacts: [isDash ? onDash(3) : on(.tile(3))], time: 1)
            #expect(notified > afterLift)
            let afterMove = notified
            controller.handle(contacts: [], time: 1.1)
            #expect(notified > afterMove)
        }
    }

    @Test func fingerOnTheBarPreventsLift() {
        let controller = controls()
        let tab = SurfaceLayout(mode: .keys).frame(of: .tab(.keys))!
        controller.handle(contacts: [on(.tile(0))], time: 0)
        controller.handle(contacts: [on(.tile(0)), c(1, tab.midX, tab.midY)], time: 0.2)
        controller.handle(contacts: [on(.tile(0))], time: 0.4)
        controller.tick(time: 1)
        controller.handle(contacts: [on(.tile(0))], time: 1.1)
        #expect(controller.controls.drag == nil)
        controller.handle(contacts: [], time: 1.2)
        #expect(env.controlEvents == [])
    }

    @Test func fingerOnTheBarDuringDragCancels() {
        let controller = controls()
        dragControlTile(controller)
        let tab = SurfaceLayout(mode: .keys).frame(of: .tab(.keys))!
        controller.handle(contacts: [on(.tile(3)), c(1, tab.midX, tab.midY)], time: 1.1)
        #expect(controller.controls.drag == nil)
        controller.handle(contacts: [], time: 1.2)
        #expect(env.controlEvents == [])
    }

    @Test func draggingOverTheBarDoesNotSwitchTheView() {
        let controller = controls()
        dragControlTile(controller)
        let tab = SurfaceLayout(mode: .keys).frame(of: .tab(.touchpad))!
        controller.handle(contacts: [c(0, tab.midX, tab.midY)], time: 1.1)
        controller.handle(contacts: [], time: 1.2)
        #expect(controller.mode == .keys)
    }

    @Test func lockDuringDragSavesNothing() {
        let controller = controls()
        dragControlTile(controller)
        controller.isLocked = true
        #expect(controller.controls.drag == nil)
        controller.isLocked = false
        controller.handle(contacts: [on(.tile(3))], time: 1.1)
        controller.handle(contacts: [], time: 1.2)
        #expect(env.controlEvents == [])
    }

    @Test func viewChangeDuringDragSavesNothing() {
        let controller = dash()
        dragDashTile(controller)
        controller.setMode(.touchpad)
        #expect(controller.dash.drag == nil)
        controller.handle(contacts: [], time: 1.1)
        #expect(env.dashMoves == [] && env.performed == [])
    }

    @Test func touchOffDuringDragSavesNothing() {
        let controller = controls()
        dragControlTile(controller)
        controller.isEnabled = false
        controller.handle(contacts: [], time: 1.1)
        #expect(env.controlEvents == [] && controller.controls.drag == nil)
    }

    @Test func unpluggingDuringDragSavesNothing() {
        let controller = dash()
        dragDashTile(controller)
        controller.deviceDisconnected()
        #expect(controller.dash.drag == nil && env.dashMoves == [])
    }

    @Test func tilesChangedDuringDragSavesNothing() {
        let controlsController = controls()
        dragControlTile(controlsController)
        controlsController.controlTilesChanged()
        #expect(controlsController.controls.drag == nil)
        controlsController.handle(contacts: [], time: 1.1)
        let dashController = dash()
        dragDashTile(dashController)
        dashController.dashTilesChanged()
        dashController.handle(contacts: [], time: 1.1)
        #expect(env.controlEvents == [] && env.dashMoves == [])
    }

    @Test func reorderCanBeDisabledForControlsOnly() {
        let controlsController = controls()
        controlsController.setControlReorderEnabled(false)
        dragControlTile(controlsController)
        #expect(controlsController.controls.drag == nil)
        let dashController = dash()
        dashController.setControlReorderEnabled(false)
        dragDashTile(dashController)
        #expect(dashController.dash.drag?.target == 3)
    }

    @Test func restingFingerLiftedWithoutMovingChangesNothing() {
        let controller = controls()
        controller.handle(contacts: [on(.tile(0))], time: 0)
        controller.tick(time: 2)
        controller.handle(contacts: [], time: 2.1)
        #expect(env.controlEvents == [])
    }

    var currentTab: TouchContact {
        let tab = SurfaceLayout(mode: .keys).frame(of: .tab(.keys))!
        return c(9, tab.midX, tab.midY)
    }

    @Test func barFingerLandingTogetherWithTheTileFingerPreventsLift() {
        let controller = controls()
        controller.handle(contacts: [currentTab, on(.tile(0))], time: 0)
        controller.tick(time: 0.81)
        #expect(controller.controls.drag == nil)
    }

    @Test func barFingerAlreadyDownPreventsLift() {
        let controller = controls()
        controller.handle(contacts: [currentTab], time: 0)
        controller.handle(contacts: [currentTab, on(.tile(0))], time: 0.1)
        controller.tick(time: 1)
        #expect(controller.controls.drag == nil)
    }

    /// Daumen auf dem aktuellen Reiter, Finger auf einer Kachel, beide heben zugleich ab:
    /// Die Kachel darf sich danach nicht von selbst abheben.
    @Test func twoFingerTapOnBarAndTileLeavesNothingBehind() {
        let controller = controls()
        controller.handle(contacts: [currentTab, on(.tile(0))], time: 0)
        controller.handle(contacts: [], time: 0.1)
        #expect(!controller.needsTicks)
        controller.tick(time: 1)
        #expect(controller.controls.drag == nil)
        controller.handle(contacts: [on(.tile(7))], time: 2)
        controller.handle(contacts: [], time: 2.05)
        #expect(env.controlEvents == [.tileTriggered(7)])
    }
}
