import Foundation
import Testing
@testable import TapTouchCore

@Suite struct KeyComboTests {
    @Test func parsesModifiersInAnyOrderAndCase() {
        let combo = KeyCombo(parsing: "Shift + CMD+5")
        #expect(combo?.modifiers == [.command, .shift])
        #expect(combo?.key == "5")
    }

    @Test func parsesSymbolsAndAliases() {
        #expect(KeyCombo(parsing: "⌃⌘q") == nil)
        #expect(KeyCombo(parsing: "⌃+⌘+q") == KeyCombo(modifiers: [.control, .command], key: "q"))
        #expect(KeyCombo(parsing: "alt+leertaste") == KeyCombo(modifiers: [.option], key: "space"))
        #expect(KeyCombo(parsing: "option+Enter") == KeyCombo(modifiers: [.option], key: "return"))
        #expect(KeyCombo(parsing: "control+command+Q") == KeyCombo(modifiers: [.control, .command], key: "q"))
    }

    @Test func plainKeyWithoutModifiers() {
        #expect(KeyCombo(parsing: "f11") == KeyCombo(modifiers: [], key: "f11"))
        #expect(KeyCombo(parsing: "up") == KeyCombo(modifiers: [], key: "up"))
    }

    @Test func rejectsNonsense() {
        for text in ["", "cmd+", "cmd+shift", "a+b", "cmd+foo", "f13", "+"] {
            #expect(KeyCombo(parsing: text) == nil, "\(text)")
        }
    }
}

@Suite struct ControlConfigTests {
    func parse(_ json: String) -> (config: ControlConfig?, problem: String?) {
        ControlConfig.parse(Data(json.utf8), texts: Texts(language: .german))
    }
    func english(_ json: String) -> (config: ControlConfig?, problem: String?) {
        ControlConfig.parse(Data(json.utf8), texts: Texts(language: .english))
    }

    func tile(_ fields: String) -> String { "{ \(fields) }" }
    func file(_ tiles: [String]) -> String { "{ \"kacheln\": [\(tiles.joined(separator: ","))] }" }
    let safari = "{ \"titel\": \"Safari\", \"aktion\": \"app\", \"wert\": \"com.apple.Safari\" }"

    @Test func defaultFileRoundTrips() {
        let result = parse(ControlConfig.defaultFileContents)
        #expect(result.config == ControlConfig.default)
        #expect(result.problem == nil)
        #expect(ControlConfig.default.problems.isEmpty)
    }

    @Test func defaultHasTenTilesWithoutTitles() {
        let tiles = ControlConfig.default.tiles
        #expect(tiles.count == 10)
        #expect(tiles.allSatisfy { $0.title == nil })
        #expect(!ControlConfig.defaultFileContents.contains("titel"))
        #expect(tiles.prefix(5).map(\.action) == [
            .app(bundleID: "com.apple.finder"), .app(bundleID: "com.apple.Safari"), .app(bundleID: "com.apple.mail"),
            .app(bundleID: "com.apple.iCal"), .app(bundleID: "com.apple.systempreferences"),
        ])
        #expect(tiles.suffix(5).map(\.symbol) == ["rectangle.3.group", "macwindow", "camera.viewfinder", "lock", "magnifyingglass"])
        #expect(tiles[7].action == .keys(KeyCombo(modifiers: [.command, .shift], key: "3")))
    }

    @Test func titleIsOptional() {
        let config = parse(file([
            "{ \"aktion\": \"app\", \"wert\": \"com.apple.Safari\" }",
            "{ \"titel\": \"\", \"aktion\": \"app\", \"wert\": \"com.apple.Safari\" }",
            "{ \"titel\": \"  \", \"aktion\": \"app\", \"wert\": \"com.apple.Safari\" }",
            "{ \"titel\": 7, \"aktion\": \"app\", \"wert\": \"com.apple.Safari\" }",
            "{ \"titel\": \" Mein Rechner \", \"aktion\": \"app\", \"wert\": \"com.apple.Safari\" }",
        ])).config
        #expect(config?.problems == [])
        #expect(config?.tiles.map(\.title) == [nil, nil, nil, nil, "Mein Rechner"])
    }

    @Test func tileProblemsInBothLanguages() {
        let tiles = [
            "3",
            "{ \"wert\": \"x\" }",
            "{ \"aktion\": \"app\", \"wert\": 5 }",
            "{ \"aktion\": \"tasten\", \"wert\": \"cmd+foo\" }",
            "{ \"aktion\": \"xyz\", \"wert\": \"1\" }",
            safari,
        ]
        #expect(parse(file(tiles)).config?.problems == [
            "Kachel 1: Der Eintrag ist kein Objekt.",
            "Kachel 2: „aktion“ fehlt oder ist leer.",
            "Kachel 3: „wert“ fehlt oder ist kein Text.",
            "Kachel 4: Tastenkürzel „cmd+foo“ ist nicht lesbar.",
            "Kachel 5: Aktion „xyz“ ist unbekannt.",
        ])
        #expect(english(file(tiles)).config?.problems == [
            "Tile 1: The entry is not an object.",
            "Tile 2: \"aktion\" is missing or empty.",
            "Tile 3: \"wert\" is missing or not text.",
            "Tile 4: Key combination \"cmd+foo\" cannot be read.",
            "Tile 5: Action \"xyz\" is unknown.",
        ])
    }

    @Test func fileProblemsInBothLanguages() {
        #expect(parse("[]").problem == "Die oberste Ebene muss ein Objekt mit dem Eintrag „kacheln“ sein.")
        #expect(english("[]").problem == "The top level must be an object with the entry \"kacheln\".")
        #expect(parse("{}").problem == "Der Eintrag „kacheln“ fehlt oder ist keine Liste.")
        #expect(english("{}").problem == "The entry \"kacheln\" is missing or not a list.")
        #expect(parse("{").problem?.hasPrefix("Die Datei ist kein gültiges JSON (") == true)
        #expect(english("{").problem?.hasPrefix("The file is not valid JSON (") == true)
        let broken = "{ \"aktion\": \"xyz\", \"wert\": \"1\" }"
        #expect(parse(file([broken])).problem == "Keine Kachel ist gültig. Kachel 1: Aktion „xyz“ ist unbekannt.")
        #expect(english(file([broken])).problem == "No tile is valid. Tile 1: Action \"xyz\" is unknown.")
        #expect(english(file(Array(repeating: safari, count: 17))).config?.problems
            == ["More than 15 tiles: only the first 15 are shown."])
    }

    @Test func parsesAllFourActionKinds() {
        let config = parse(file([
            safari,
            "{ \"titel\": \"Foto\", \"symbol\": \"camera\", \"aktion\": \"tasten\", \"wert\": \"cmd+shift+5\" }",
            "{ \"titel\": \"Fokus\", \"aktion\": \"kurzbefehl\", \"wert\": \"Fokus an\" }",
            "{ \"titel\": \"Web\", \"aktion\": \"adresse\", \"wert\": \"https://example.com\" }",
        ])).config
        #expect(config?.tiles.map(\.action) == [
            .app(bundleID: "com.apple.Safari"),
            .keys(KeyCombo(modifiers: [.command, .shift], key: "5")),
            .shortcut(name: "Fokus an"),
            .address("https://example.com"),
        ])
        #expect(config?.tiles[1].symbol == "camera")
        #expect(config?.tiles[0].symbol == nil)
        #expect(config?.problems == [])
    }

    @Test func skipsBrokenTilesAndNamesThem() {
        let config = parse(file([safari, "{ \"titel\": \"X\", \"aktion\": \"xyz\", \"wert\": \"1\" }", safari])).config
        #expect(config?.tiles.count == 2)
        #expect(config?.problems == ["Kachel 2: Aktion „xyz“ ist unbekannt."])
    }

    @Test func missingFieldsAndWrongTypesAreProblems() {
        let config = parse(file([
            "{ \"aktion\": \"app\", \"wert\": \"com.apple.Safari\" }",
            "{ \"titel\": \"A\", \"aktion\": \"app\", \"wert\": 5 }",
            "{ \"titel\": \"  \", \"aktion\": \"app\", \"wert\": \"com.apple.Safari\" }",
            "3",
            safari,
        ])).config
        #expect(config?.tiles.count == 3)
        #expect(config?.problems.count == 2)
        #expect(config?.problems.first?.hasPrefix("Kachel 2:") == true)
        #expect(config?.problems.last?.hasPrefix("Kachel 4:") == true)
    }

    @Test func unreadableKeyComboIsAProblem() {
        let config = parse(file([safari, "{ \"titel\": \"K\", \"aktion\": \"tasten\", \"wert\": \"cmd+foo\" }"])).config
        #expect(config?.tiles.count == 1)
        #expect(config?.problems == ["Kachel 2: Tastenkürzel „cmd+foo“ ist nicht lesbar."])
    }

    @Test func moreThanFifteenAreCut() {
        let config = parse(file(Array(repeating: safari, count: 17))).config
        #expect(config?.tiles.count == 15)
        #expect(config?.problems == ["Mehr als 15 Kacheln: nur die ersten 15 werden gezeigt."])
    }

    @Test func emptyListIsValid() {
        let result = parse(file([]))
        #expect(result.config?.tiles.isEmpty == true)
        #expect(result.config?.problems == [])
        #expect(result.problem == nil)
    }

    @Test func brokenFileGivesNoConfigButAReason() {
        for text in ["{", "[]", "{}", "{ \"kacheln\": 3 }", ""] {
            let result = parse(text)
            #expect(result.config == nil, "\(text)")
            #expect(result.problem?.isEmpty == false, "\(text)")
        }
    }

    /// Eine Datei, in der keine einzige Kachel stimmt, darf die Ansicht nicht leeren.
    @Test func fileWithOnlyBrokenTilesIsRejectedAsAWhole() {
        let broken = "{ \"titel\": \"X\", \"aktion\": \"xyz\", \"wert\": \"1\" }"
        let result = parse(file([broken, broken]))
        #expect(result.config == nil)
        #expect(result.problem?.contains("Kachel 1") == true)
    }

    // MARK: Kürzel-Listen an Programmen

    func chrome(_ shortcuts: String) -> String {
        "{ \"aktion\": \"app\", \"wert\": \"com.google.Chrome\", \"kacheln\": \(shortcuts) }"
    }
    func combo(_ value: String) -> String { "{ \"aktion\": \"tasten\", \"wert\": \"\(value)\" }" }

    @Test func appTileCarriesItsKeyCombinations() {
        let config = parse(file([safari, chrome("""
            [ { "titel": "Zurück", "symbol": "gobackward.10", "aktion": "tasten", "wert": "j" },
              { "titel": "Vor", "wert": "l" },
              { "aktion": "tasten", "wert": "cmd+t" } ]
            """)])).config
        #expect(config?.problems == [])
        #expect(config?.tiles[1].shortcuts == [
            ControlTile(title: "Zurück", symbol: "gobackward.10", action: .keys(KeyCombo(modifiers: [], key: "j"))),
            ControlTile(title: "Vor", symbol: nil, action: .keys(KeyCombo(modifiers: [], key: "l"))),
            ControlTile(title: nil, symbol: nil, action: .keys(KeyCombo(modifiers: [.command], key: "t"))),
        ])
        #expect(config?.tiles[1].hasPage == true)
        #expect(config?.tiles[0].shortcuts == [])
        #expect(config?.tiles[0].hasPage == false)
    }

    @Test func emptyKeyCombinationListMeansNoPage() {
        let config = parse(file([chrome("[]")])).config
        #expect(config?.problems == [])
        #expect(config?.tiles[0].hasPage == false)
    }

    @Test func brokenKeyCombinationsAreSkippedAndNamedInBothLanguages() {
        let list = "[ \(combo("j")), { \"aktion\": \"app\", \"wert\": \"x\" }, \(combo("cmd+foo")), 3, { \"titel\": \"A\" } ]"
        let german = parse(file([safari, chrome(list)])).config
        #expect(german?.tiles[1].shortcuts.count == 1)
        #expect(german?.problems == [
            "Kachel 2, Kürzel 2: Aktion „app“ ist auf einer Programm-Seite nicht möglich, nur „tasten“ und „menü“.",
            "Kachel 2, Kürzel 3: Tastenkürzel „cmd+foo“ ist nicht lesbar.",
            "Kachel 2, Kürzel 4: Der Eintrag ist kein Objekt.",
            "Kachel 2, Kürzel 5: „wert“ fehlt oder ist kein Text.",
        ])
        #expect(english(file([safari, chrome(list)])).config?.problems == [
            "Tile 2, key combination 2: Action \"app\" is not possible on an app page, only \"tasten\" and \"menü\".",
            "Tile 2, key combination 3: Key combination \"cmd+foo\" cannot be read.",
            "Tile 2, key combination 4: The entry is not an object.",
            "Tile 2, key combination 5: \"wert\" is missing or not text.",
        ])
    }

    @Test func moreThanFourteenKeyCombinationsAreCut() {
        let list = "[" + Array(repeating: combo("j"), count: 16).joined(separator: ",") + "]"
        #expect(ControlLayout.maxPageShortcuts == 14)
        let german = parse(file([chrome(list)])).config
        #expect(german?.tiles[0].shortcuts.count == 14)
        #expect(german?.problems == ["Kachel 1: Mehr als 14 Kürzel: nur die ersten 14 werden gezeigt."])
        #expect(english(file([chrome(list)])).config?.problems
            == ["Tile 1: More than 14 key combinations: only the first 14 are shown."])
    }

    @Test(arguments: ["3", "{}", "\"x\"", "null"])
    func keyCombinationListOfTheWrongTypeIsAProblemButTheTileStays(value: String) {
        let german = parse(file([chrome(value)])).config
        #expect(german?.tiles.count == 1)
        #expect(german?.tiles[0].hasPage == false)
        #expect(german?.problems == ["Kachel 1: „kacheln“ ist keine Liste."])
        #expect(english(file([chrome(value)])).config?.problems == ["Tile 1: \"kacheln\" is not a list."])
    }

    @Test func keyCombinationListOnlyBelongsToApps() {
        let tile = "{ \"aktion\": \"tasten\", \"wert\": \"f11\", \"kacheln\": [\(combo("j"))] }"
        let german = parse(file([tile])).config
        #expect(german?.tiles.count == 1)
        #expect(german?.tiles[0].shortcuts == [])
        #expect(german?.problems == ["Kachel 1: „kacheln“ gibt es nur bei Programmen."])
        #expect(english(file([tile])).config?.problems == ["Tile 1: \"kacheln\" is only possible for apps."])
    }

    /// Nur Kacheln der obersten Ebene entscheiden, ob die Datei als Ganzes gilt.
    @Test func appWithOnlyBrokenKeyCombinationsIsStillAValidTile() {
        let result = parse(file([chrome("[ 3 ]")]))
        #expect(result.config?.tiles.count == 1)
        #expect(result.problem == nil)
    }

    // MARK: Seite eines Kürzels

    @Test func keyCombinationCanNameItsWebSite() {
        let config = parse(file([chrome("""
            [ { "wert": "j", "seite": "https://www.YouTube.com/watch" }, { "wert": "cmd+t" } ]
            """)])).config
        #expect(config?.problems == [])
        #expect(config?.tiles[0].shortcuts.map(\.site) == ["youtube.com", nil])
    }

    /// Ohne lesbare Webseite wäre die Kachel überall zu sehen und schickte überall ihre Tasten.
    @Test func keyCombinationWithAnUnreadableSiteIsDropped() {
        let list = "[ { \"wert\": \"j\", \"seite\": \"obsidian://x\" }, { \"wert\": \"l\", \"seite\": 5 }, { \"wert\": \"f\" } ]"
        let german = parse(file([chrome(list)])).config
        #expect(german?.tiles[0].shortcuts.count == 1)
        #expect(german?.problems == ["Kachel 1, Kürzel 1: Seite „obsidian://x“ ist nicht lesbar.",
                                     "Kachel 1, Kürzel 2: „seite“ ist kein Text."])
        #expect(english(file([chrome(list)])).config?.problems
            == ["Tile 1, key combination 1: Site \"obsidian://x\" cannot be read.",
                "Tile 1, key combination 2: \"seite\" is not text."])
    }

    func combos(_ count: Int, site: String? = nil) -> [String] {
        (0..<count).map { _ in site.map { "{ \"wert\": \"j\", \"seite\": \"\($0)\" }" } ?? combo("j") }
    }

    @Test func fourteenTilesAreCountedPerSite() {
        let list = "[" + (combos(4) + combos(10, site: "a.com") + combos(10, site: "b.com")).joined(separator: ",") + "]"
        let config = parse(file([chrome(list)])).config
        #expect(config?.problems == [])
        #expect(config?.tiles[0].shortcuts.count == 24)
    }

    @Test func tooManyTilesForOneSiteAreCutAndNamed() {
        let list = "[" + (combos(4) + combos(11, site: "a.com") + combos(3, site: "b.com")).joined(separator: ",") + "]"
        let german = parse(file([safari, chrome(list)])).config
        #expect(german?.tiles[1].shortcuts.count == 17)
        #expect(german?.tiles[1].shortcuts.filter { $0.site == "a.com" }.count == 10)
        #expect(german?.problems == ["Kachel 2: Mehr als 14 Kürzel für „a.com“: nur die ersten werden gezeigt."])
        #expect(english(file([safari, chrome(list)])).config?.problems
            == ["Tile 2: More than 14 key combinations for \"a.com\": only the first are shown."])
    }

    @Test func nestedSitesAreCountedTogether() {
        let list = "[" + (combos(4) + combos(6, site: "youtube.com") + combos(6, site: "music.youtube.com")).joined(separator: ",") + "]"
        let config = parse(file([chrome(list)])).config
        #expect(config?.tiles[0].shortcuts.filter { $0.site == "youtube.com" }.count == 6)
        #expect(config?.tiles[0].shortcuts.filter { $0.site == "music.youtube.com" }.count == 4)
        #expect(config?.problems == ["Kachel 1: Mehr als 14 Kürzel für „music.youtube.com“: nur die ersten werden gezeigt."])
    }

    @Test func tooManyGeneralTilesAreCutAsBefore() {
        let list = "[" + (combos(16) + combos(2, site: "a.com")).joined(separator: ",") + "]"
        let config = parse(file([chrome(list)])).config
        #expect(config?.tiles[0].shortcuts.filter { $0.site == nil }.count == 14)
        #expect(config?.problems.first == "Kachel 1: Mehr als 14 Kürzel: nur die ersten 14 werden gezeigt.")
        #expect(config?.tiles[0].shortcuts.filter { $0.site == "a.com" }.isEmpty == true)
    }

    @Test func siteOnAMainPageTileIsIgnored() {
        let config = parse(file(["{ \"aktion\": \"tasten\", \"wert\": \"f11\", \"seite\": \"youtube.com\" }"])).config
        #expect(config?.problems == [])
        #expect(config?.tiles[0].site == nil)
    }

    // MARK: Menübefehle

    func menu(_ fields: String) -> String { "{ \"aktion\": \"menü\", \(fields) }" }

    @Test func menuCommandWithTwoAndThreeNames() {
        let config = parse(file([chrome("""
            [ { "aktion": "menü", "wert": ["Tab", "Website stummschalten"] },
              { "titel": "Mail", "symbol": "envelope", "aktion": "menu", "wert": ["Datei", "Teilen", "Link per E-Mail versenden"],
                "tasten": "cmd+shift+i", "auch": ["Anders", "Noch anders"], "seite": "youtube.com" } ]
            """)])).config
        #expect(config?.problems == [])
        #expect(config?.tiles[0].shortcuts.map(\.action) == [
            .menu(MenuPath(names: ["Tab", "Website stummschalten"])),
            .menu(MenuPath(names: ["Datei", "Teilen", "Link per E-Mail versenden"], alternates: ["Anders", "Noch anders"],
                           fallback: KeyCombo(modifiers: [.command, .shift], key: "i"))),
        ])
        #expect(config?.tiles[0].shortcuts[1].title == "Mail")
        #expect(config?.tiles[0].shortcuts[1].symbol == "envelope")
        #expect(config?.tiles[0].shortcuts[1].site == "youtube.com")
    }

    @Test func menuNamesAreKeptExactly() {
        let names = ["Datei öffnen…", " Rand ", "A > B", "„x“ \\\"y\\\"", "Tab\u{00A0}neu"]
        for name in names {
            let json = "[ { \"aktion\": \"menü\", \"wert\": [\"Menü\", \"\(name)\"] } ]"
            let config = parse(file([chrome(json)])).config
            let expected = name.replacingOccurrences(of: "\\\"", with: "\"")
            #expect(config?.tiles[0].shortcuts.first?.action == .menu(MenuPath(names: ["Menü", expected])), "\(name)")
        }
    }

    @Test func brokenMenuCommandsInBothLanguages() {
        let list = """
            [ { "aktion": "menü", "wert": "Tab" },
              { "aktion": "menü", "wert": ["Tab"] },
              { "aktion": "menü", "wert": ["a", "b", "c", "d"] },
              { "aktion": "menü", "wert": ["Tab", ""] },
              { "aktion": "menü", "wert": ["Tab", "  "] },
              { "aktion": "menü", "wert": ["Tab", 5] },
              { "aktion": "menü" },
              { "aktion": "menü", "wert": ["Tab", "x"], "auch": "y" },
              { "aktion": "menü", "wert": ["Tab", "x"], "auch": ["y", 3] },
              { "aktion": "menü", "wert": ["Tab", "x"], "auch": [""] },
              { "aktion": "menü", "wert": ["Tab", "x"], "tasten": "cmd+foo" },
              { "aktion": "menü", "wert": ["Tab", "x"], "tasten": 5 },
              { "wert": "j" } ]
            """
        let german = parse(file([chrome(list)])).config
        #expect(german?.tiles[0].shortcuts.count == 1)
        let list2 = "„wert“ muss eine Liste aus zwei oder drei Namen sein."
        let also = "„auch“ muss eine Liste von Namen sein."
        #expect(german?.problems == (1...7).map { "Kachel 1, Kürzel \($0): \(list2)" }
            + (8...10).map { "Kachel 1, Kürzel \($0): \(also)" }
            + ["Kachel 1, Kürzel 11: Tastenkürzel „cmd+foo“ ist nicht lesbar.",
               "Kachel 1, Kürzel 12: „tasten“ ist kein Text."])
        let english = english(file([chrome(list)])).config
        #expect(english?.problems.first == "Tile 1, key combination 1: \"wert\" must be a list of two or three names.")
        #expect(english?.problems[7] == "Tile 1, key combination 8: \"auch\" must be a list of names.")
        #expect(english?.problems.last == "Tile 1, key combination 12: \"tasten\" is not text.")
    }

    @Test func menuCommandOnTheMainPageIsAnUnknownAction() {
        let config = parse(file([safari, "{ \"aktion\": \"menü\", \"wert\": [\"Tab\", \"x\"] }"])).config
        #expect(config?.tiles.count == 1)
        #expect(config?.problems == ["Kachel 2: Aktion „menü“ ist unbekannt."])
    }
}
