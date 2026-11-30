import Testing
@testable import TapTouchCore

@Suite struct MenuCommandTests {
    func node(_ title: String, _ enabled: Bool = true, _ children: [MenuNode] = []) -> MenuNode {
        MenuNode(title: title, isEnabled: enabled, children: children)
    }
    var menus: [MenuNode] {
        [
            node("Datei", true, [
                node("Neuer Tab"), node(""), node("Teilen", true, [node("AirDrop"), node("Mail", false)]),
                node("Vollbildmodus", false), node("Vollbildmodus"), node("Auswerfen", false), node("Auswerfen", false),
            ]),
            node("Verlauf", false, [node("Zurück"), node("Vorwärts", false), node("Seitenleiste einblenden")]),
        ]
    }
    func find(_ names: [String], also: [String] = []) -> MenuCommand.Lookup {
        MenuCommand.find(MenuPath(names: names, alternates: also), in: menus)
    }

    @Test func findsACommandInAMenu() {
        #expect(find(["Datei", "Neuer Tab"]) == .found([0, 0]))
        #expect(find(["Verlauf", "Zurück"]) == .found([1, 0]))
    }

    @Test func findsACommandInASubmenu() {
        #expect(find(["Datei", "Teilen", "AirDrop"]) == .found([0, 2, 0]))
        #expect(find(["Datei", "Teilen", "Mail"]) == .disabled)
    }

    @Test func missingAtEveryLevel() {
        #expect(find(["Bearbeiten", "Kopieren"]) == .missing)
        #expect(find(["Datei", "Gibt es nicht"]) == .missing)
        #expect(find(["Datei", "Gibt es nicht", "AirDrop"]) == .missing)
        #expect(find(["Datei", "Teilen", "Gibt es nicht"]) == .missing)
        #expect(find(["Datei", "Neuer Tab", "x"]) == .missing)
    }

    @Test func greyedOutCommand() {
        #expect(find(["Verlauf", "Vorwärts"]) == .disabled)
    }

    @Test func amongEntriesOfTheSameNameTheFirstAvailableWins() {
        #expect(find(["Datei", "Vollbildmodus"]) == .found([0, 4]))
        #expect(find(["Datei", "Auswerfen"]) == .disabled)
    }

    @Test func findsACommandUnderAnotherName() {
        #expect(find(["Verlauf", "Seitenleiste ausblenden"]) == .missing)
        #expect(find(["Verlauf", "Seitenleiste ausblenden"], also: ["Seitenleiste einblenden"]) == .found([1, 2]))
    }

    @Test func otherNamesOnlyCountOnTheLastLevel() {
        #expect(find(["Ablage", "Neuer Tab"], also: ["Datei"]) == .missing)
        #expect(find(["Datei", "Share", "AirDrop"], also: ["Teilen"]) == .missing)
    }

    @Test func namesAreComparedExactly() {
        #expect(find(["Datei", "neuer tab"]) == .missing)
        #expect(find(["Datei", "Neuer Tab "]) == .missing)
        #expect(find(["Datei", "Neuer"]) == .missing)
    }

    @Test func separatorsAreNeverFound() {
        #expect(find(["Datei", ""]) == .missing)
    }

    @Test func tooShortOrTooLongPathsAreMissing() {
        #expect(find(["Datei"]) == .missing)
        #expect(find([]) == .missing)
        #expect(find(["Datei", "Teilen", "AirDrop", "x"]) == .missing)
    }

    // MARK: Entscheidung

    let combo = KeyCombo(modifiers: [.command], key: "t")

    @Test func decisions() {
        #expect(MenuCommand.decide(.found([0, 1]), fallback: combo, canRetry: true) == .press([0, 1]))
        #expect(MenuCommand.decide(.disabled, fallback: combo, canRetry: true) == .unavailable)
        #expect(MenuCommand.decide(.disabled, fallback: nil, canRetry: false) == .unavailable)
        #expect(MenuCommand.decide(.missing, fallback: combo, canRetry: true) == nil)
        #expect(MenuCommand.decide(.missing, fallback: nil, canRetry: true) == nil)
        #expect(MenuCommand.decide(.missing, fallback: combo, canRetry: false) == .sendKeys(combo))
        #expect(MenuCommand.decide(.missing, fallback: nil, canRetry: false) == .notFound)
    }

    // MARK: Kürzel aus den Angaben von macOS

    func shortcut(_ character: String?, _ modifiers: Int?, _ key: Int? = nil) -> String? {
        MenuCommand.shortcut(character: character, modifiers: modifiers, virtualKey: key)?.fileText
    }

    @Test func shortcutsWithLetters() {
        #expect(shortcut("T", 0) == "cmd+t")
        #expect(shortcut("N", 1) == "shift+cmd+n")
        #expect(shortcut("W", 3) == "alt+shift+cmd+w")
        #expect(shortcut("Q", 4) == "ctrl+cmd+q")
        #expect(shortcut("Ö", 0) == "cmd+ö")
        #expect(shortcut(",", 0) == "cmd+,")
        #expect(shortcut("A", 8) == "a")
        #expect(shortcut("A", 9) == "shift+a")
        #expect(shortcut("SS", 0) == "cmd+ß")
    }

    @Test func noShortcut() {
        #expect(shortcut("", 8) == nil)
        #expect(shortcut(nil, 0) == nil)
        #expect(shortcut("", 0) == nil)
        #expect(shortcut("T", nil) == nil)
        #expect(shortcut("AB", 0) == nil)
        #expect(shortcut("🎤", 8, 128) == nil)
    }

    @Test func shortcutsWithTheGlobeKeyCannotBeWritten() {
        #expect(shortcut("F", 24) == nil)
        #expect(shortcut("F", 28) == nil)
        #expect(shortcut("C", 16) == nil)
    }

    @Test func shortcutsWithSpecialKeys() {
        #expect(shortcut("\t", 12, 48) == "ctrl+tab")
        #expect(shortcut("\t", 13, 48) == "ctrl+shift+tab")
        #expect(shortcut("", 1, 51) == "shift+cmd+delete")
        #expect(shortcut("⎋", 2, 53) == "alt+cmd+esc")
        #expect(shortcut("", 0, 36) == "cmd+return")
        #expect(shortcut(" ", 0, 49) == "cmd+space")
        #expect(shortcut("", 0, 123) == "cmd+left")
        #expect(shortcut("", 0, 124) == "cmd+right")
        #expect(shortcut("", 0, 125) == "cmd+down")
        #expect(shortcut("", 0, 126) == "cmd+up")
        let functionKeys = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]
        for (index, code) in functionKeys.enumerated() {
            #expect(shortcut("", 8, code) == "f\(index + 1)")
        }
    }

    @Test func everyShortcutCanBeReadBackFromTheFile() {
        for (character, modifiers, key) in [("T", 0, nil), ("\t", 13, 48), ("", 8, 122), ("Ö", 3, nil)] as [(String, Int, Int?)] {
            let combo = MenuCommand.shortcut(character: character, modifiers: modifiers, virtualKey: key)
            #expect(combo != nil)
            #expect(combo.flatMap { KeyCombo(parsing: $0.fileText) } == combo)
        }
    }

    // MARK: Derselbe Befehl

    @Test func sameCommand() {
        let a = MenuPath(names: ["Tab", "Stumm"])
        #expect(MenuCommand.isSame(a, MenuPath(names: ["Tab", "Stumm"], fallback: combo)))
        #expect(MenuCommand.isSame(a, MenuPath(names: ["Tab", "Laut"], alternates: ["Stumm"])))
        #expect(MenuCommand.isSame(MenuPath(names: ["Tab", "Laut"], alternates: ["Stumm"]), a))
        #expect(!MenuCommand.isSame(a, MenuPath(names: ["Datei", "Stumm"])))
        #expect(!MenuCommand.isSame(a, MenuPath(names: ["Tab", "Laut"])))
        #expect(!MenuCommand.isSame(a, MenuPath(names: ["Tab", "Unter", "Stumm"])))
    }

    /// Das Ersatz-Kürzel geht an das vorderste Programm: Ist das inzwischen ein anderes, geht nichts.
    @Test func fallbackKeysAreOnlySentWhileTheAppIsInFront() {
        #expect(MenuCommand.decide(.missing, fallback: combo, canRetry: false, appIsInFront: false) == .notInFront)
        #expect(MenuCommand.decide(.missing, fallback: combo, canRetry: false, appIsInFront: true) == .sendKeys(combo))
        #expect(MenuCommand.decide(.missing, fallback: nil, canRetry: false, appIsInFront: false) == .notFound)
        #expect(MenuCommand.decide(.found([0, 1]), fallback: combo, canRetry: false, appIsInFront: false) == .press([0, 1]))
        #expect(MenuCommand.decide(.missing, fallback: combo, canRetry: true, appIsInFront: false) == nil)
    }
}
