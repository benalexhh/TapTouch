import Testing
@testable import TapTouchCore

@Suite struct TileNamingTests {
    let german = Texts(language: .german)
    let english = Texts(language: .english)

    func name(_ action: TileAction, title: String? = nil, _ texts: Texts, app: String? = nil) -> String {
        TileNaming.title(for: ControlTile(title: title, symbol: nil, action: action), texts: texts) { _ in app }
    }
    func keys(_ text: String) -> TileAction { .keys(KeyCombo(parsing: text)!) }

    @Test func ownTitleWinsForEveryAction() {
        let actions: [TileAction] = [.app(bundleID: "com.apple.iCal"), keys("cmd+shift+3"), .shortcut(name: "TV an"),
                                     .address("https://apple.com")]
        for action in actions {
            #expect(name(action, title: "Meins", german, app: "Kalender") == "Meins")
            #expect(name(action, title: "Meins", english, app: "Calendar") == "Meins")
        }
    }

    @Test func appUsesTheNameTheSystemGives() {
        #expect(name(.app(bundleID: "com.apple.iCal"), english, app: "Calendar") == "Calendar")
        #expect(name(.app(bundleID: "com.apple.iCal"), german, app: "Kalender") == "Kalender")
    }

    @Test func appThatIsNotInstalledShowsItsIdentifier() {
        #expect(name(.app(bundleID: "com.example.Missing"), english) == "com.example.Missing")
        #expect(name(.app(bundleID: "com.example.Missing"), english, app: "") == "com.example.Missing")
    }

    @Test(arguments: [
        ("ctrl+up", "Mission Control", "Mission Control"),
        ("f11", "Schreibtisch zeigen", "Show Desktop"),
        ("cmd+shift+3", "Bildschirmfoto", "Screenshot"),
        ("cmd+shift+4", "Bildschirmfoto (Ausschnitt)", "Screenshot (Selection)"),
        ("cmd+shift+5", "Bildschirmfoto-Werkzeug", "Screenshot Tool"),
        ("ctrl+cmd+q", "Bildschirm sperren", "Lock Screen"),
        ("cmd+space", "Spotlight", "Spotlight"),
    ])
    func knownCombosHaveBuiltInNames(combo: String, de: String, en: String) {
        #expect(name(keys(combo), german) == de)
        #expect(name(keys(combo), english) == en)
    }

    @Test(arguments: ["command+shift+3", "⌘+⇧+3", "Shift + Cmd + 3"])
    func spellingOfTheComboDoesNotMatter(combo: String) {
        #expect(name(keys(combo), english) == "Screenshot")
    }

    @Test(arguments: [
        ("ctrl+cmd+w", "⌃⌘W"), ("alt+shift+cmd+k", "⌥⇧⌘K"), ("ctrl+alt+shift+cmd+k", "⌃⌥⇧⌘K"), ("f5", "F5"),
        ("cmd+left", "⌘←"), ("cmd+right", "⌘→"), ("up", "↑"), ("alt+down", "⌥↓"),
        ("return", "↩"), ("shift+tab", "⇧⇥"), ("cmd+delete", "⌘⌫"), ("esc", "esc"), ("cmd+ä", "⌘Ä"), ("cmd+,", "⌘,"),
    ])
    func unknownCombosUseMacNotation(combo: String, expected: String) {
        #expect(name(keys(combo), german) == expected)
        #expect(name(keys(combo), english) == expected)
    }

    @Test func spaceIsSpelledOut() {
        #expect(name(keys("alt+space"), german) == "⌥Leertaste")
        #expect(name(keys("alt+space"), english) == "⌥Space")
    }

    @Test func shortcutUsesItsName() {
        #expect(name(.shortcut(name: "TV anschalten"), english) == "TV anschalten")
    }

    @Test(arguments: [
        ("https://www.apple.com/de", "apple.com"),
        ("http://WWW.Example.org:8080/x", "example.org"),
        ("https://music.apple.com/library", "music.apple.com"),
        ("obsidian://open?vault=x", "obsidian://open?vault=x"),
        ("apple.com", "apple.com"),
        ("https:///pfad", "https:///pfad"),
        ("https://www.", "https://www."),
        ("kein gültiger text %%", "kein gültiger text %%"),
    ])
    func addressShowsTheHostOfWebAddresses(address: String, expected: String) {
        #expect(name(.address(address), english) == expected)
    }

    @Test func menuCommandIsNamedAfterItsCommand() {
        let action = TileAction.menu(MenuPath(names: ["Datei", "Teilen", "Link per E-Mail versenden"]))
        #expect(name(action, german) == "Link per E-Mail versenden")
        #expect(name(action, title: "Mail", english) == "Mail")
    }

    @Test(arguments: [
        ("ctrl+cmd+w", "ctrl+cmd+w"), ("shift+alt+cmd+k", "alt+shift+cmd+k"), ("cmd+control+option+shift+k", "ctrl+alt+shift+cmd+k"),
        ("f5", "f5"), ("cmd+left", "cmd+left"), ("return", "return"), ("shift+tab", "shift+tab"), ("cmd+delete", "cmd+delete"),
        ("esc", "esc"), ("cmd+ä", "cmd+ä"), ("cmd+,", "cmd+,"), ("alt+leertaste", "alt+space"), ("j", "j"),
    ])
    func fileTextOfAKeyCombination(text: String, expected: String) {
        let combo = KeyCombo(parsing: text)!
        #expect(combo.fileText == expected)
        #expect(KeyCombo(parsing: combo.fileText) == combo)
    }
}
