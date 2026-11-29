import Testing
@testable import TapTouchCore

/// macOS merkt sich die Sondertasten-Markierung jeder gesendeten Taste, bis ein Ereignis sie
/// überschreibt. Der Plan sorgt dafür, dass danach wieder der wahre Zustand gilt.
@Suite struct KeyPostPlannerTests {
    func key(_ kind: PostedKey.Kind, _ code: UInt16, _ modifiers: Set<KeyModifier> = [], isRepeat: Bool = false) -> PostedKey {
        PostedKey(kind: kind, keyCode: code, modifiers: modifiers, isRepeat: isRepeat)
    }

    @Test func plainKeyNeedsNoCleanup() {
        var p = KeyPostPlanner()
        #expect(p.plan(down(12)) == [key(.keyDown, 12)])
        #expect(p.plan(up(12)) == [key(.keyUp, 12)])
    }

    @Test func armedModifierIsClearedAfterItsKey() {
        var p = KeyPostPlanner()
        #expect(p.plan(down(12, [.shift])) == [key(.keyDown, 12, [.shift])])
        #expect(p.plan(up(12, [.shift])) == [key(.keyUp, 12, [.shift]), key(.flagsChanged, 56, [])])
    }

    @Test func capsLockDoesNotStayBehindInTheSystem() {
        var p = KeyPostPlanner()
        _ = p.plan(down(12, [.capsLock]))
        #expect(p.plan(up(12, [.capsLock])) == [key(.keyUp, 12, [.capsLock]), key(.flagsChanged, 56, [])])
    }

    @Test func heldModifierStaysWhileHeldAndClearsOnRelease() {
        var p = KeyPostPlanner()
        #expect(p.plan(.modifierDown(.shift, keyCode: 56)) == [key(.flagsChanged, 56, [.shift])])
        #expect(p.plan(down(12, [.shift])) == [key(.keyDown, 12, [.shift])])
        #expect(p.plan(up(12, [.shift])) == [key(.keyUp, 12, [.shift])])
        #expect(p.plan(.modifierUp(.shift, keyCode: 56)) == [key(.flagsChanged, 56, [])])
    }

    @Test func afterAnArmedKeyTheHeldModifiersAreRestored() {
        var p = KeyPostPlanner()
        _ = p.plan(.modifierDown(.shift, keyCode: 60))
        _ = p.plan(down(37, [.shift, .option]))
        #expect(p.plan(up(37, [.shift, .option])) == [key(.keyUp, 37, [.shift, .option]), key(.flagsChanged, 56, [.shift])])
    }

    @Test func twoHeldModifiers() {
        var p = KeyPostPlanner()
        _ = p.plan(.modifierDown(.command, keyCode: 55))
        #expect(p.plan(.modifierDown(.shift, keyCode: 56)) == [key(.flagsChanged, 56, [.command, .shift])])
        #expect(p.plan(.modifierUp(.command, keyCode: 55)) == [key(.flagsChanged, 55, [.shift])])
    }

    @Test func repeatIsPassedOn() {
        var p = KeyPostPlanner()
        #expect(p.plan(down(51, isRepeat: true)) == [key(.keyDown, 51, [], isRepeat: true)])
    }

    @Test func releasingEverythingLeavesTheSystemClean() {
        // So meldet KeyboardState.releaseAll(): erst die Taste, dann die gehaltene Sondertaste.
        var p = KeyPostPlanner()
        _ = p.plan(.modifierDown(.shift, keyCode: 56))
        _ = p.plan(down(51, [.shift, .command]))
        let posted = p.plan(up(51, [.shift, .command])) + p.plan(.modifierUp(.shift, keyCode: 56))
        #expect(posted.last == key(.flagsChanged, 56, []))
    }
}

@Suite struct KeyPostPlannerRepeatTests {
    func key(_ kind: PostedKey.Kind, _ code: UInt16, _ modifiers: Set<KeyModifier> = [], isRepeat: Bool = false) -> PostedKey {
        PostedKey(kind: kind, keyCode: code, modifiers: modifiers, isRepeat: isRepeat)
    }

    /// So meldet der Tastatur-Zustand es, wenn ⌘ während der Wiederholung abgehoben wird:
    /// Danach darf nichts mehr ⌘ tragen und am Ende ist das System sauber.
    @Test func heldSetChangingDuringRepeatStaysConsistent() {
        var p = KeyPostPlanner()
        var posted = p.plan(.modifierDown(.command, keyCode: 55))
        posted += p.plan(down(51, [.command]))
        posted += p.plan(down(51, [.command], isRepeat: true))
        posted += p.plan(.modifierUp(.command, keyCode: 55))
        posted += p.plan(down(51, [], isRepeat: true))
        posted += p.plan(up(51, []))
        #expect(posted.suffix(3) == [key(.flagsChanged, 55, []), key(.keyDown, 51, [], isRepeat: true), key(.keyUp, 51, [])])
    }

    /// Echte Funktionstasten tragen die fn-Markierung; die Systemkürzel (F11 = Schreibtisch
    /// zeigen) verlangen sie, sonst landet die Taste als unbekannte Eingabe in der App.
    @Test func functionKeysCarryTheFunctionFlag() {
        for code: UInt16 in [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111] {
            #expect(key(.keyDown, code, []).carriesFunctionFlag)
            #expect(key(.keyUp, code, []).carriesFunctionFlag)
            #expect(!key(.keyDown, code, []).carriesNumericPadFlag)
        }
    }

    @Test func arrowKeysCarryFunctionAndNumericPadFlags() {
        for code: UInt16 in 123...126 {
            #expect(key(.keyDown, code, []).carriesFunctionFlag)
            #expect(key(.keyDown, code, []).carriesNumericPadFlag)
        }
    }

    @Test func ordinaryKeysAndModifierChangesCarryNeither() {
        for posted in [key(.keyDown, 12, []), key(.keyDown, 49, []), key(.keyDown, 36, []),
                       key(.flagsChanged, 123, []), key(.flagsChanged, 103, [])] {
            #expect(!posted.carriesFunctionFlag && !posted.carriesNumericPadFlag)
        }
    }
}
