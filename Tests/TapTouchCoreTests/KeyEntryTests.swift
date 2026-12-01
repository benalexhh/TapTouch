import Testing
@testable import TapTouchCore

@Suite struct KeyEntryTests {
    @Test func aPlainLetterBecomesItsKey() {
        #expect(KeyEntry.combo(virtualKey: 38, character: "j", modifiers: [])?.fileText == "j")
    }

    @Test func theKeyCountsNotWhatOptionOrShiftMakeOfIt() {
        #expect(KeyEntry.combo(virtualKey: 37, character: "l", modifiers: [.option])?.fileText == "alt+l")
        #expect(KeyEntry.combo(virtualKey: 18, character: "1", modifiers: [.shift])?.fileText == "shift+1")
    }

    @Test func specialKeysAreNamedByTheirKeyCode() {
        #expect(KeyEntry.combo(virtualKey: 49, character: " ", modifiers: [.command])?.fileText == "cmd+space")
        #expect(KeyEntry.combo(virtualKey: 126, character: nil, modifiers: [.control])?.fileText == "ctrl+up")
        #expect(KeyEntry.combo(virtualKey: 103, character: nil, modifiers: [])?.fileText == "f11")
    }

    @Test func capsLockIsNotAModifier() {
        let combo = KeyEntry.combo(virtualKey: 126, character: nil, modifiers: [.control, .capsLock])
        #expect(combo == KeyCombo(modifiers: [.control], key: "up"))
    }

    @Test func upperCaseCharactersAreLowered() {
        #expect(KeyEntry.combo(virtualKey: 38, character: "J", modifiers: [])?.key == "j")
    }

    @Test func aSharpSIsKept() {
        #expect(KeyEntry.combo(virtualKey: 27, character: "ß", modifiers: [.command])?.fileText == "cmd+ß")
    }

    @Test func keysTheFileCannotWriteAreRefused() {
        // F13 hat keinen Namen in der Datei und erzeugt kein Zeichen.
        #expect(KeyEntry.combo(virtualKey: 105, character: nil, modifiers: []) == nil)
        #expect(KeyEntry.combo(virtualKey: 30, character: "+", modifiers: []) == nil)
        #expect(KeyEntry.combo(virtualKey: 0, character: "", modifiers: []) == nil)
        #expect(KeyEntry.combo(virtualKey: 0, character: "ab", modifiers: []) == nil)
        #expect(KeyEntry.combo(virtualKey: 0, character: nil, modifiers: [.command]) == nil)
        #expect(KeyEntry.combo(virtualKey: 0, character: "\u{a0}", modifiers: []) == nil)
    }

    @Test func aCharacterThatSpellsAModifierNameIsNotPossibleButSingleCharactersAre() {
        #expect(KeyEntry.isWritable(KeyCombo(modifiers: [.command], key: "⌘")) == false)
        #expect(KeyEntry.isWritable(KeyCombo(modifiers: [.command], key: "t")))
        #expect(KeyEntry.isWritable(KeyCombo(modifiers: [], key: "f13")) == false)
    }

    @Test func namedKeysCoverTheFileNames() {
        #expect(KeyEntry.namedKey(virtualKey: 36) == "return")
        #expect(KeyEntry.namedKey(virtualKey: 53) == "esc")
        #expect(KeyEntry.namedKey(virtualKey: 122) == "f1")
        #expect(KeyEntry.namedKey(virtualKey: 111) == "f12")
        #expect(KeyEntry.namedKey(virtualKey: 0) == nil)
    }

    @Test func thePickerOffersLettersDigitsThenSpecialKeys() {
        let choices = KeyEntry.choices(current: nil) { _ in true }
        #expect(choices.count == 26 + 10 + 21)
        #expect(choices.first == "a")
        #expect(choices[25] == "z")
        #expect(choices[26] == "0")
        #expect(choices[35] == "9")
        #expect(Array(choices[36...44]) == ["space", "return", "tab", "delete", "esc", "left", "right", "up", "down"])
        #expect(choices[45] == "f1")
        #expect(choices.last == "f12")
    }

    @Test func thePickerLeavesOutWhatTheLayoutCannotSend() {
        let choices = KeyEntry.choices(current: nil) { !("0"..."9").contains($0) }
        #expect(choices.count == 26 + 21)
        #expect(!choices.contains("5"))
    }

    @Test func thePickerShowsTheCurrentKeyEvenIfUnusual() {
        #expect(KeyEntry.choices(current: "ö") { _ in true }.last == "ö")
        #expect(KeyEntry.choices(current: "a") { _ in true }.filter { $0 == "a" }.count == 1)
        // Auch wenn die Belegung sie gerade nicht senden kann.
        #expect(KeyEntry.choices(current: "я") { $0 != "я" }.last == "я")
        #expect(KeyEntry.choices(current: "a") { $0 != "a" }.last == "a")
    }
}

@Suite struct KeyEntryTextsTests {
    let german = Texts(language: .german)
    let english = Texts(language: .english)

    @Test func keysAreNamedTheMacWay() {
        #expect(german.keyName("space") == "Leertaste")
        #expect(english.keyName("space") == "Space")
        #expect(german.keyName("j") == "J")
        #expect(german.keyName("up") == "↑")
        #expect(german.keyName("f11") == "F11")
        #expect(german.notation(for: KeyCombo(modifiers: [.command, .shift], key: "4")) == "⇧⌘4")
    }

    @Test func theFieldSpeaksBothLanguages() {
        #expect(german.addKeyCombo == "Tastenkürzel hinzufügen …")
        #expect(english.addKeyCombo == "Add Key Combination…")
        #expect(german.record == "Aufnehmen")
        #expect(english.record == "Record")
        #expect(german.recording == "Tasten drücken …")
        #expect(english.recording == "Press keys…")
        #expect(german.keyNotUsable == "Diese Taste lässt sich nicht verwenden.")
        #expect(english.keyNotUsable == "This key cannot be used.")
        #expect(german.keyComboAlreadyThere == "Dieses Kürzel liegt dort schon.")
        #expect(english.keyComboAlreadyThere == "This key combination is already there.")
        #expect(german.systemKeysHint.contains("⌘Leertaste"))
        #expect(english.systemKeysHint.contains("⌘Space"))
    }
}
