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
        ControlConfig.parse(Data(json.utf8))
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

    @Test func defaultHasTenTilesInOrder() {
        #expect(ControlConfig.default.tiles.map(\.title) == [
            "Finder", "Safari", "Mail", "Kalender", "Systemeinstellungen",
            "Mission Control", "Schreibtisch zeigen", "Bildschirmfoto", "Bildschirm sperren", "Spotlight",
        ])
        #expect(ControlConfig.default.tiles[0].action == .app(bundleID: "com.apple.finder"))
        #expect(ControlConfig.default.tiles[7].action == .keys(KeyCombo(modifiers: [.command, .shift], key: "3")))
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
        #expect(config?.tiles.count == 1)
        #expect(config?.problems.count == 4)
        #expect(config?.problems.first?.hasPrefix("Kachel 1:") == true)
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
}
