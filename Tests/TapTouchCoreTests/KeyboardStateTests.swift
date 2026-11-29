import Testing
@testable import TapTouchCore

/// Ein Finger mitten auf der Taste mit diesem Code.
func finger(_ id: Int, on keyCode: UInt16) -> TouchContact {
    let frame = KeyboardLayout.standard.keys.first { $0.keyCode == keyCode }!.frame
    return TouchContact(id: id, x: frame.midX, y: frame.midY)
}

func keyID(_ keyCode: UInt16) -> Int {
    KeyboardLayout.standard.keys.first { $0.keyCode == keyCode }!.id
}

func down(_ code: UInt16, _ modifiers: Set<KeyModifier> = [], isRepeat: Bool = false) -> KeyEvent {
    .down(keyCode: code, modifiers: modifiers, isRepeat: isRepeat)
}

func up(_ code: UInt16, _ modifiers: Set<KeyModifier> = []) -> KeyEvent {
    .up(keyCode: code, modifiers: modifiers)
}

// Tastencodes: q 12, w 13, p 35
@Suite struct KeyboardStatePressTests {
    @Test func touchDownPressesTheKey() {
        var k = KeyboardState()
        #expect(k.update(contacts: [finger(0, on: 12)], time: 0) == [down(12)])
        #expect(k.pressedKeyIDs == [keyID(12)])
    }

    @Test func liftReleasesTheKey() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 12)], time: 0)
        #expect(k.update(contacts: [], time: 0.1) == [up(12)])
        #expect(k.pressedKeyIDs.isEmpty)
    }

    @Test func overlappingFingersKeepOrder() {
        var k = KeyboardState()
        var events = k.update(contacts: [finger(0, on: 12)], time: 0)
        events += k.update(contacts: [finger(0, on: 12), finger(1, on: 13)], time: 0.05)
        events += k.update(contacts: [finger(1, on: 13)], time: 0.1)
        events += k.update(contacts: [], time: 0.15)
        #expect(events == [down(12), down(13), up(12), up(13)])
    }

    @Test func slidingDoesNotChangeTheKey() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 12)], time: 0)
        #expect(k.update(contacts: [finger(0, on: 35)], time: 0.05) == [])
        #expect(k.update(contacts: [], time: 0.1) == [up(12)])
    }

    @Test func twoFingersOnOneKeyPressOnce() {
        var k = KeyboardState()
        var events = k.update(contacts: [finger(0, on: 12)], time: 0)
        events += k.update(contacts: [finger(0, on: 12), finger(1, on: 12)], time: 0.02)
        events += k.update(contacts: [finger(1, on: 12)], time: 0.04)
        #expect(events == [down(12)])
        #expect(k.update(contacts: [], time: 0.06) == [up(12)])
    }

    @Test func touchOutsideKeysIsIgnoredUntilLift() {
        var k = KeyboardState()
        #expect(k.update(contacts: [c(0, 0.5, 0.95)], time: 0) == [])
        #expect(k.update(contacts: [finger(0, on: 12)], time: 0.05) == [])
        #expect(k.update(contacts: [], time: 0.1) == [])
    }

    @Test func reusedFingerIDIsANewPress() {
        var k = KeyboardState()
        var events = k.update(contacts: [finger(0, on: 12)], time: 0)
        events += k.update(contacts: [], time: 0.05)
        events += k.update(contacts: [finger(0, on: 13)], time: 0.1)
        #expect(events == [down(12), up(12), down(13)])
    }

    @Test func releaseAllReleasesEverything() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 13), finger(1, on: 12)], time: 0)
        #expect(k.releaseAll() == [up(12), up(13)])
        #expect(k.pressedKeyIDs.isEmpty)
        #expect(k.releaseAll() == [])
    }

    @Test func forgettingFingersAllowsTheSameIDToPressAgain() {
        // Nach dem Abstecken kommt kein „abgehoben“ mehr; dieselbe Finger-ID muss wieder tippen können.
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 12)], time: 0)
        _ = k.releaseAll()
        k.forgetFingers()
        #expect(k.update(contacts: [finger(0, on: 13)], time: 5) == [down(13)])
    }

    @Test func fingersStillDownAfterReleaseAllAreIgnored() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 12)], time: 0)
        _ = k.releaseAll()
        #expect(k.update(contacts: [finger(0, on: 12)], time: 0.05) == [])
        #expect(k.update(contacts: [], time: 0.1) == [])
        #expect(k.update(contacts: [finger(0, on: 12)], time: 0.2) == [down(12)])
    }
}

// Tastencodes: ⇧ links 56, ⇧ rechts 60, ⌘ 55, ⌥ 58, ⇪ 57, ⌫ 51, ← 123, esc 53, l 37
@Suite struct KeyboardStateModifierTests {
    func tap(_ k: inout KeyboardState, _ code: UInt16, at time: Double) -> [KeyEvent] {
        k.update(contacts: [finger(9, on: code)], time: time) + k.update(contacts: [], time: time + 0.03)
    }

    @Test func heldShiftAppliesToKeysTypedMeanwhile() {
        var k = KeyboardState()
        var events = k.update(contacts: [finger(0, on: 56)], time: 0)
        #expect(k.heldModifiers == [.shift])
        events += k.update(contacts: [finger(0, on: 56), finger(1, on: 12)], time: 0.1)
        events += k.update(contacts: [finger(0, on: 56)], time: 0.2)
        events += k.update(contacts: [], time: 0.3)
        #expect(events == [.modifierDown(.shift, keyCode: 56), down(12, [.shift]), up(12, [.shift]),
                           .modifierUp(.shift, keyCode: 56)])
        #expect(k.armedModifiers.isEmpty && k.heldModifiers.isEmpty)
    }

    @Test func tappedShiftAppliesToTheNextKeyOnly() {
        var k = KeyboardState()
        #expect(tap(&k, 56, at: 0) == [.modifierDown(.shift, keyCode: 56), .modifierUp(.shift, keyCode: 56)])
        #expect(k.armedModifiers == [.shift])
        #expect(tap(&k, 12, at: 0.2) == [down(12, [.shift]), up(12, [.shift])])
        #expect(k.armedModifiers.isEmpty)
        #expect(tap(&k, 13, at: 0.4) == [down(13), up(13)])
    }

    @Test func tappingAnArmedModifierAgainDisarmsIt() {
        var k = KeyboardState()
        _ = tap(&k, 56, at: 0)
        _ = tap(&k, 60, at: 0.2)                      // die rechte Umschalttaste hebt die linke Vormerkung auf
        #expect(k.armedModifiers.isEmpty)
        #expect(tap(&k, 12, at: 0.4) == [down(12), up(12)])
    }

    @Test func twoArmedModifiersCombine() {
        var k = KeyboardState()
        _ = tap(&k, 55, at: 0)
        _ = tap(&k, 56, at: 0.2)
        #expect(k.armedModifiers == [.command, .shift])
        #expect(tap(&k, 12, at: 0.4) == [down(12, [.command, .shift]), up(12, [.command, .shift])])
    }

    @Test func heldAndArmedCombine() {
        var k = KeyboardState()
        _ = tap(&k, 58, at: 0)
        _ = k.update(contacts: [finger(0, on: 56)], time: 0.2)
        #expect(k.activeModifiers == [.option, .shift])
        let events = k.update(contacts: [finger(0, on: 56), finger(1, on: 37)], time: 0.3)
        #expect(events == [down(37, [.option, .shift])])
        #expect(k.armedModifiers.isEmpty && k.heldModifiers == [.shift])
    }

    @Test func aModifierHeldWhileTypingIsNotArmedOnRelease() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 56)], time: 0)
        _ = k.update(contacts: [finger(0, on: 56), finger(1, on: 12)], time: 0.1)
        _ = k.update(contacts: [], time: 0.2)
        #expect(k.armedModifiers.isEmpty)
    }

    @Test func leftAndRightModifierCountOnce() {
        var k = KeyboardState()
        var events = k.update(contacts: [finger(0, on: 56)], time: 0)
        events += k.update(contacts: [finger(0, on: 56), finger(1, on: 60)], time: 0.1)
        events += k.update(contacts: [finger(1, on: 60)], time: 0.2)
        #expect(events == [.modifierDown(.shift, keyCode: 56)])
        #expect(k.heldModifiers == [.shift])
        #expect(k.update(contacts: [], time: 0.3) == [.modifierUp(.shift, keyCode: 56)])
    }

    @Test func keyUpCarriesTheModifiersOfItsDown() {
        var k = KeyboardState()
        _ = tap(&k, 56, at: 0)
        #expect(k.update(contacts: [finger(0, on: 12)], time: 0.2) == [down(12, [.shift])])
        #expect(k.armedModifiers.isEmpty)
        #expect(k.update(contacts: [], time: 0.4) == [up(12, [.shift])])
    }

    @Test func capsLockLatchesAndSendsNoKeyOfItsOwn() {
        var k = KeyboardState()
        #expect(tap(&k, 57, at: 0) == [])
        #expect(k.isCapsLockOn)
        #expect(k.activeModifiers == [.capsLock])
        #expect(tap(&k, 12, at: 0.2) == [down(12, [.capsLock]), up(12, [.capsLock])])
        #expect(tap(&k, 13, at: 0.4) == [down(13, [.capsLock]), up(13, [.capsLock])])   // bleibt eingerastet
        #expect(tap(&k, 57, at: 0.6) == [])
        #expect(k.isCapsLockOn == false)
        #expect(tap(&k, 12, at: 0.8) == [down(12), up(12)])
    }

    @Test func capsLockDoesNotConsumeArmedModifiers() {
        var k = KeyboardState()
        _ = tap(&k, 55, at: 0)
        _ = tap(&k, 57, at: 0.2)
        #expect(k.armedModifiers == [.command])
        #expect(tap(&k, 12, at: 0.4) == [down(12, [.command, .capsLock]), up(12, [.command, .capsLock])])
    }

    @Test func heldKeyRepeatsAfterDelayThenAtInterval() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 51)], time: 0)
        #expect(k.needsTicks)
        #expect(k.tick(time: 0.49) == [])
        #expect(k.tick(time: 0.5) == [down(51, isRepeat: true)])
        #expect(k.tick(time: 0.55) == [])
        #expect(k.tick(time: 0.59) == [down(51, isRepeat: true)])
    }

    @Test func repeatStopsOnRelease() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 51)], time: 0)
        _ = k.tick(time: 0.5)
        _ = k.update(contacts: [], time: 0.6)
        #expect(k.tick(time: 0.7) == [])
        #expect(k.needsTicks == false)
    }

    @Test func atMostOneRepeatPerTick() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 51)], time: 0)
        #expect(k.tick(time: 0.5).count == 1)
        #expect(k.tick(time: 10).count == 1)
        #expect(k.tick(time: 10.05) == [])
        #expect(k.tick(time: 10.09).count == 1)
    }

    @Test func newerKeyTakesOverRepeat() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 51)], time: 0)
        _ = k.update(contacts: [finger(0, on: 51), finger(1, on: 123)], time: 0.3)
        #expect(k.tick(time: 0.6) == [])
        #expect(k.tick(time: 0.8) == [down(123, isRepeat: true)])
    }

    @Test func repeatCarriesTheModifiersOfItsFirstDown() {
        var k = KeyboardState()
        _ = tap(&k, 56, at: 0)
        _ = k.update(contacts: [finger(0, on: 123)], time: 0.2)
        #expect(k.tick(time: 0.7) == [down(123, [.shift], isRepeat: true)])
    }

    @Test func modifiersCapsLockAndEscDoNotRepeat() {
        for code in [UInt16(56), 57, 53] {
            var k = KeyboardState()
            _ = k.update(contacts: [finger(0, on: code)], time: 0)
            #expect(k.needsTicks == false)
            #expect(k.tick(time: 2) == [])
        }
    }

    @Test func releaseAllReleasesModifiersAndClearsArmed() {
        var k = KeyboardState()
        _ = tap(&k, 55, at: 0)                                                        // ⌘ vorgemerkt
        _ = k.update(contacts: [finger(0, on: 56), finger(1, on: 51)], time: 0.2)     // ⇧ und ⌫ gehalten
        #expect(k.releaseAll() == [up(51, [.shift, .command]), .modifierUp(.shift, keyCode: 56)])
        #expect(k.armedModifiers.isEmpty && k.heldModifiers.isEmpty && k.pressedKeyIDs.isEmpty)
        #expect(k.needsTicks == false)
        #expect(k.tick(time: 5) == [])
    }
}

@Suite struct KeyboardStateReviewFixTests {
    func tap(_ k: inout KeyboardState, _ code: UInt16, at time: Double) -> [KeyEvent] {
        k.update(contacts: [finger(9, on: code)], time: time) + k.update(contacts: [], time: time + 0.03)
    }

    @Test func modifierLiftedDuringRepeatStopsActing() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 55)], time: 0)                           // ⌘ halten
        _ = k.update(contacts: [finger(0, on: 55), finger(1, on: 51)], time: 0.1)       // ⌫ dazu
        #expect(k.tick(time: 0.6) == [down(51, [.command], isRepeat: true)])
        _ = k.update(contacts: [finger(1, on: 51)], time: 0.65)                         // ⌘ zuerst abheben
        #expect(k.tick(time: 0.7) == [down(51, [], isRepeat: true)])
        #expect(k.update(contacts: [], time: 0.75) == [up(51, [])])
    }

    @Test func modifierAddedDuringRepeatStartsActing() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 123)], time: 0)                           // ← halten
        #expect(k.tick(time: 0.5) == [down(123, isRepeat: true)])
        _ = k.update(contacts: [finger(0, on: 123), finger(1, on: 56)], time: 0.55)     // ⇧ dazu
        #expect(k.tick(time: 0.6) == [down(123, [.shift], isRepeat: true)])
    }

    @Test func pressedKeyModifiersShowWhatIsTyped() {
        var k = KeyboardState()
        _ = tap(&k, 56, at: 0)                                                          // ⇧ vorgemerkt
        _ = k.update(contacts: [finger(0, on: 0)], time: 0.2)                           // a gedrückt, Vormerkung verbraucht
        #expect(k.armedModifiers.isEmpty)
        #expect(k.pressedKeyModifiers[keyID(0)] == [.shift])
        _ = k.update(contacts: [], time: 0.3)
        #expect(k.pressedKeyModifiers.isEmpty)
    }

    @Test func escStopsAnotherKeysRepeat() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 51)], time: 0)
        _ = k.update(contacts: [finger(0, on: 51), finger(1, on: 53)], time: 0.3)
        #expect(k.tick(time: 1) == [])
        #expect(k.needsTicks == false)
    }

    @Test func capsLockStopsAnotherKeysRepeat() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 51)], time: 0)
        _ = k.update(contacts: [finger(0, on: 51), finger(1, on: 57)], time: 0.3)
        #expect(k.tick(time: 1) == [])
    }

    @Test func capsLockTappedWhileShiftHeldDoesNotArmShift() {
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 56)], time: 0)
        _ = k.update(contacts: [finger(0, on: 56), finger(1, on: 57)], time: 0.1)
        _ = k.update(contacts: [], time: 0.2)
        #expect(k.armedModifiers.isEmpty)
    }

    @Test func repeatKeepsTheSystemPaceWithCoarseTicks() {
        // Ticks kommen alle 20 ms; die Wiederholung soll trotzdem alle 1/12 s feuern, nicht langsamer.
        var k = KeyboardState()
        _ = k.update(contacts: [finger(0, on: 51)], time: 0)
        var count = 0
        for step in 0...50 {                                                             // 0,50 s bis 1,50 s
            count += k.tick(time: 0.5 + Double(step) * 0.02).count
        }
        #expect(count == 13)                                                             // 1 + zwölf weitere in einer Sekunde
    }
}
