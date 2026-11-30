import Foundation
import Testing
@testable import TapTouchCore

@Suite struct ControlDocumentTests {
    func document(_ text: String) -> ControlDocument? { ControlDocument(data: Data(text.utf8)) }
    func file(_ tiles: [String], extra: String = "") -> String { "{ \(extra)\"kacheln\": [\(tiles.joined(separator: ","))] }" }
    func text(_ document: ControlDocument) -> String { String(decoding: document.fileData(), as: UTF8.self) }
    let safari = "{ \"titel\": \"Safari\", \"aktion\": \"app\", \"wert\": \"com.apple.Safari\" }"
    let spotlight = "{ \"titel\": \"Suche\", \"symbol\": \"magnifyingglass\", \"aktion\": \"tasten\", \"wert\": \"⌘+Leertaste\" }"
    var standard: ControlDocument { document(ControlConfig.defaultFileContents)! }

    @Test func defaultFileIsEditable() {
        #expect(document(ControlConfig.defaultFileContents)?.tiles == ControlConfig.default.tiles)
    }

    @Test func brokenFilesAreNotEditable() {
        #expect(document("{") == nil)
        #expect(document("{}") == nil)
        #expect(document(file([safari, "{ \"titel\": \"X\", \"aktion\": \"xyz\", \"wert\": \"1\" }"])) == nil)
    }

    @Test func emptyListIsEditable() {
        #expect(document(file([]))?.tiles == [])
    }

    @Test func addAppAppendsATile() {
        var d = standard
        let added = d.addApp(bundleID: "com.apple.Notes")
        #expect(added)
        #expect(d.tiles.count == 11)
        #expect(d.tiles.last == ControlTile(title: nil, symbol: nil, action: .app(bundleID: "com.apple.Notes")))
        #expect(d.containsApp(bundleID: "com.apple.Notes"))
    }

    @Test func addAppRefusesDuplicates() {
        var d = standard
        let again = d.addApp(bundleID: "com.apple.safari")
        #expect(!again)
        #expect(d.tiles.count == 10)
    }

    @Test func addAppRefusesBeyondFifteen() {
        var d = standard
        for index in 0..<5 {
            let added = d.addApp(bundleID: "test.app\(index)")
            #expect(added)
        }
        let tooMany = d.addApp(bundleID: "test.one.more")
        #expect(!tooMany)
        #expect(d.tiles.count == 15)
    }

    @Test func removeAndMove() {
        var d = standard
        d.remove(at: 0)
        #expect(d.tiles.first?.action == .app(bundleID: "com.apple.Safari"))
        d.move(from: 0, to: 2)
        #expect(d.tiles.prefix(3).map(\.action)
            == [.app(bundleID: "com.apple.mail"), .app(bundleID: "com.apple.iCal"), .app(bundleID: "com.apple.Safari")])
        d.remove(at: 99)
        d.move(from: 99, to: 0)
        d.move(from: 0, to: 99)
        #expect(d.tiles.count == 9)
    }

    @Test func writtenFileParsesToTheSameTiles() {
        var d = standard
        d.addApp(bundleID: "com.apple.Notes")
        d.move(from: 10, to: 0)
        d.remove(at: 3)
        let parsed = ControlConfig.parse(d.fileData(), texts: Texts(language: .german))
        #expect(parsed.config?.tiles == d.tiles)
        #expect(parsed.config?.problems == [])
        #expect(ControlDocument(data: d.fileData())?.tiles == d.tiles)
    }

    @Test func unknownFieldsSurviveWriting() {
        var d = document(file(["{ \"titel\": \"Safari\", \"notiz\": \"x\", \"farbe\": 3, \"aktion\": \"app\", \"wert\": \"com.apple.Safari\" }"]))!
        d.addApp(bundleID: "com.apple.Notes")
        let written = text(d)
        #expect(written.contains("\"notiz\": \"x\""))
        #expect(written.contains("\"farbe\": 3"))
    }

    @Test func originalSpellingSurvivesWriting() {
        var d = document(file([spotlight, safari]))!
        d.move(from: 1, to: 0)
        #expect(text(d).contains("\"wert\": \"⌘+Leertaste\""))
    }

    @Test func extraTopLevelFieldsSurviveWriting() {
        var d = document(file([safari], extra: "\"version\": 2, "))!
        d.remove(at: 0)
        #expect(text(d).contains("\"version\": 2"))
        #expect(ControlDocument(data: d.fileData())?.tiles == [])
    }

    @Test func writtenFileHasOneTilePerLineInFixedFieldOrder() {
        let d = document(file([spotlight, "{ \"zusatz\": true, \"wert\": \"com.apple.Safari\", \"aktion\": \"app\", \"titel\": \"Safari\" }"]))!
        #expect(text(d) == """
        {
          "kacheln": [
            { "titel": "Suche", "symbol": "magnifyingglass", "aktion": "tasten", "wert": "⌘+Leertaste" },
            { "titel": "Safari", "aktion": "app", "wert": "com.apple.Safari", "zusatz": true }
          ]
        }

        """)
    }

    @Test func titlesWithQuotesAndSlashesAreWrittenCorrectly() {
        var d = document(file([safari, "{ \"titel\": \"A \\\"B\\\" /C\\\\D\", \"aktion\": \"app\", \"wert\": \"test.app\" }"]))!
        d.move(from: 1, to: 0)
        #expect(text(d).contains("/C"))
        #expect(!text(d).contains("\\/"))
        #expect(ControlDocument(data: d.fileData())?.tiles.first?.title == "A \"B\" /C\\D")
    }

    @Test func addedAppIsWrittenWithoutATitle() {
        var d = document(file([safari]))!
        d.addApp(bundleID: "com.apple.Notes")
        #expect(text(d).contains("    { \"aktion\": \"app\", \"wert\": \"com.apple.Notes\" }\n"))
        #expect(d.tiles.last?.title == nil)
    }

    @Test func movingAndRemovingKeepTitlesAsTheyAre() {
        let untitled = "{ \"aktion\": \"app\", \"wert\": \"com.apple.mail\" }"
        var d = document(file([safari, untitled, spotlight]))!
        d.move(from: 0, to: 1)
        d.remove(at: 2)
        #expect(text(d) == """
        {
          "kacheln": [
            { "aktion": "app", "wert": "com.apple.mail" },
            { "titel": "Safari", "aktion": "app", "wert": "com.apple.Safari" }
          ]
        }

        """)
        #expect(d.tiles.map(\.title) == [nil, "Safari"])
    }

    @Test func emptyDocumentWritesAnEmptyList() {
        #expect(ControlConfig.parse(document(file([]))!.fileData(), texts: Texts(language: .german)).config?.tiles == [])
    }

    // MARK: Kürzel-Listen

    let chrome = "{ \"aktion\": \"app\", \"wert\": \"com.google.Chrome\", \"kacheln\": [{ \"titel\": \"Zurück\", \"symbol\": \"gobackward.10\", \"aktion\": \"tasten\", \"wert\": \"j\" }, { \"wert\": \"⌘+T\", \"notiz\": 1 }] }"

    @Test func keyCombinationListsSurviveEveryEdit() {
        var d = document(file([safari, chrome, spotlight]))!
        #expect(d.tiles[1].shortcuts.count == 2)
        d.move(from: 1, to: 2)
        d.remove(at: 0)
        d.addApp(bundleID: "com.apple.Notes")
        let written = text(d)
        #expect(written.contains("""
            { "aktion": "app", "wert": "com.google.Chrome", "kacheln": [
                { "titel": "Zurück", "symbol": "gobackward.10", "aktion": "tasten", "wert": "j" },
                { "wert": "⌘+T", "notiz": 1 }
            ] },

        """))
        let again = ControlDocument(data: d.fileData())
        #expect(again?.tiles == d.tiles)
        #expect(again?.tiles[1].shortcuts.count == 2)
    }

    @Test func fileWithABrokenKeyCombinationIsNotEditable() {
        let broken = "{ \"aktion\": \"app\", \"wert\": \"com.google.Chrome\", \"kacheln\": [{ \"wert\": \"cmd+foo\" }] }"
        #expect(document(file([safari, broken])) == nil)
    }

    @Test func siteSurvivesEveryEdit() {
        let tile = "{ \"aktion\": \"app\", \"wert\": \"com.google.Chrome\", \"kacheln\": [{ \"wert\": \"j\", \"seite\": \"YouTube.com\" }] }"
        var d = document(file([safari, tile]))!
        d.move(from: 1, to: 0)
        d.addApp(bundleID: "com.apple.Notes")
        #expect(text(d).contains("{ \"wert\": \"j\", \"seite\": \"YouTube.com\" }"))
        #expect(ControlDocument(data: d.fileData())?.tiles[0].shortcuts[0].site == "youtube.com")
    }

    // MARK: Seite eines Programms bearbeiten

    let bare = "{ \"aktion\": \"app\", \"wert\": \"com.google.Chrome\" }"
    let handwritten = "{ \"aktion\": \"app\", \"wert\": \"com.google.Chrome\", \"kacheln\": [{ \"titel\": \"Zurück\", \"wert\": \"⌘+J\", \"seite\": \"YouTube.com\", \"notiz\": 1 }] }"
    let mute = MenuPath(names: ["Tab", "Website stummschalten"])
    let newTab = MenuPath(names: ["Datei", "Neuer Tab"], fallback: KeyCombo(modifiers: [.command], key: "t"))

    /// Nach jeder Änderung muss die geschriebene Datei dieselben Kacheln ergeben.
    func check(_ d: ControlDocument) {
        #expect(ControlDocument(data: d.fileData())?.tiles == d.tiles)
    }

    @Test func firstMenuCommandCreatesThePage() {
        var d = document(file([safari, bare]))!
        let added = d.addMenuCommand(mute, title: nil, symbol: nil, toTile: 1)
        #expect(added)
        #expect(text(d).contains("""
            { "aktion": "app", "wert": "com.google.Chrome", "kacheln": [
                { "aktion": "menü", "wert": ["Tab", "Website stummschalten"] }
            ] }
        """))
        #expect(d.tiles[1].shortcuts.map(\.action) == [.menu(mute)])
        check(d)
    }

    @Test func menuCommandIsWrittenWithTitleSymbolAndFallback() {
        var d = document(file([bare]))!
        d.addMenuCommand(newTab, title: "Neu", symbol: "plus.square", toTile: 0)
        #expect(text(d).contains("{ \"titel\": \"Neu\", \"symbol\": \"plus.square\", \"aktion\": \"menü\", \"wert\": [\"Datei\", \"Neuer Tab\"], \"tasten\": \"cmd+t\" }"))
        #expect(d.tiles[0].shortcuts[0].title == "Neu")
        check(d)
    }

    @Test func addingKeepsHandwrittenEntriesAsTheyAre() {
        var d = document(file([handwritten]))!
        d.addMenuCommand(mute, title: nil, symbol: nil, toTile: 0)
        #expect(text(d).contains("{ \"titel\": \"Zurück\", \"wert\": \"⌘+J\", \"seite\": \"YouTube.com\", \"notiz\": 1 },"))
        #expect(d.tiles[0].shortcuts.count == 2)
        #expect(d.tiles[0].shortcuts[0].site == "youtube.com")
        check(d)
    }

    @Test func addingIsRefusedWhenItCannotWork() {
        var d = document(file([safari, handwritten, spotlight]))!
        let before = text(d)
        let outOfRange = d.addMenuCommand(mute, title: nil, symbol: nil, toTile: 9)
        let notAnApp = d.addMenuCommand(mute, title: nil, symbol: nil, toTile: 2)
        #expect(!outOfRange && !notAnApp)
        d.addMenuCommand(mute, title: nil, symbol: nil, toTile: 1)
        let twice = d.addMenuCommand(mute, title: "Anders", symbol: nil, toTile: 1)
        #expect(!twice)
        d.setAlternates(["Stummschaltung aufheben"], at: 1, ofTile: 1)
        let underOtherName = d.addMenuCommand(MenuPath(names: ["Tab", "Stummschaltung aufheben"]), title: nil, symbol: nil, toTile: 1)
        #expect(!underOtherName)
        #expect(d.tiles[1].shortcuts.count == 2)
        #expect(before != text(d))
    }

    @Test func pageHoldsFourteenTiles() {
        var d = document(file([bare]))!
        for index in 0..<14 {
            let added = d.addMenuCommand(MenuPath(names: ["Menü", "Befehl \(index)"]), title: nil, symbol: nil, toTile: 0)
            #expect(added)
        }
        let tooMany = d.addMenuCommand(MenuPath(names: ["Menü", "Zu viel"]), title: nil, symbol: nil, toTile: 0)
        #expect(!tooMany)
        #expect(d.tiles[0].shortcuts.count == 14)
        check(d)
    }

    @Test func removingTheLastTileRemovesThePage() {
        var d = document(file([handwritten]))!
        d.addMenuCommand(mute, title: nil, symbol: nil, toTile: 0)
        let first = d.removeShortcut(at: 0, ofTile: 0)
        #expect(first)
        #expect(d.tiles[0].shortcuts.map(\.action) == [.menu(mute)])
        d.removeShortcut(at: 0, ofTile: 0)
        #expect(text(d).components(separatedBy: "\"kacheln\"").count == 2)
        #expect(text(d).contains("{ \"aktion\": \"app\", \"wert\": \"com.google.Chrome\" }"))
        #expect(d.tiles[0].shortcuts.isEmpty)
        let nothingLeft = d.removeShortcut(at: 0, ofTile: 0)
        #expect(!nothingLeft)
        check(d)
    }

    @Test func movingATileOnThePage() {
        var d = document(file([handwritten]))!
        d.addMenuCommand(mute, title: nil, symbol: nil, toTile: 0)
        d.addMenuCommand(newTab, title: nil, symbol: nil, toTile: 0)
        let moved = d.moveShortcut(from: 2, to: 0, ofTile: 0)
        #expect(moved)
        #expect(d.tiles[0].shortcuts.map { TileNaming.title(for: $0, texts: Texts(language: .german)) { _ in nil } }
            == ["Neuer Tab", "Zurück", "Website stummschalten"])
        let same = d.moveShortcut(from: 1, to: 1, ofTile: 0)
        let outside = d.moveShortcut(from: 0, to: 7, ofTile: 0)
        #expect(!same && !outside)
        check(d)
    }

    @Test func changingTitleAndSymbol() {
        var d = document(file([handwritten]))!
        d.addMenuCommand(mute, title: nil, symbol: nil, toTile: 0)
        d.updateShortcut(at: 0, ofTile: 0, title: "10 s zurück", symbol: "gobackward.10")
        d.updateShortcut(at: 1, ofTile: 0, title: "Stumm", symbol: "speaker.slash")
        #expect(text(d).contains("{ \"titel\": \"10 s zurück\", \"symbol\": \"gobackward.10\", \"wert\": \"⌘+J\", \"seite\": \"YouTube.com\", \"notiz\": 1 }"))
        #expect(d.tiles[0].shortcuts[1].title == "Stumm")
        d.updateShortcut(at: 1, ofTile: 0, title: "  ", symbol: nil)
        #expect(d.tiles[0].shortcuts[1].title == nil)
        #expect(d.tiles[0].shortcuts[1].symbol == nil)
        #expect(text(d).contains("{ \"aktion\": \"menü\", \"wert\": [\"Tab\", \"Website stummschalten\"] }"))
        let unchanged = d.updateShortcut(at: 1, ofTile: 0, title: nil, symbol: nil)
        let outside = d.updateShortcut(at: 5, ofTile: 0, title: "x", symbol: nil)
        #expect(!unchanged && !outside)
        check(d)
    }

    @Test func otherNamesOfAMenuCommand() {
        var d = document(file([handwritten]))!
        d.addMenuCommand(mute, title: nil, symbol: nil, toTile: 0)
        let set = d.setAlternates(["Stummschaltung aufheben", "Website stummschalten", "", "Stummschaltung aufheben"], at: 1, ofTile: 0)
        #expect(set)
        #expect(text(d).contains("\"wert\": [\"Tab\", \"Website stummschalten\"], \"auch\": [\"Stummschaltung aufheben\"] }"))
        #expect(d.tiles[0].shortcuts[1].action == .menu(MenuPath(names: mute.names, alternates: ["Stummschaltung aufheben"])))
        d.setAlternates([], at: 1, ofTile: 0)
        #expect(!text(d).contains("auch"))
        let onKeys = d.setAlternates(["x"], at: 0, ofTile: 0)
        #expect(!onKeys)
        check(d)
    }

    /// Ein offenes Blatt merkt sich, wofür es geöffnet wurde: Liegt dort inzwischen etwas
    /// anderes, darf es nichts ändern.
    @Test func knowsWhetherATileIsStillWhereASheetExpectsIt() {
        var d = document(file([safari, handwritten, spotlight]))!
        let chromeTile = d.tiles[1]
        let shortcut = chromeTile.shortcuts[0]
        #expect(d.holds(chromeTile, atTile: 1))
        #expect(d.holds(shortcut, at: 0, ofTile: 1))
        #expect(!d.holds(chromeTile, atTile: 0))
        #expect(!d.holds(chromeTile, atTile: 9))
        #expect(!d.holds(shortcut, at: 1, ofTile: 1))
        #expect(!d.holds(shortcut, at: 0, ofTile: 0))
        d.move(from: 1, to: 0)
        #expect(!d.holds(chromeTile, atTile: 1))
        #expect(d.holds(chromeTile, atTile: 0))
        d.addMenuCommand(mute, title: nil, symbol: nil, toTile: 0)
        #expect(!d.holds(chromeTile, atTile: 0))
        #expect(d.holds(shortcut, at: 0, ofTile: 0))
    }

    // MARK: Webseite einer Kachel

    func command(_ number: Int) -> MenuPath { MenuPath(names: ["Menü", "Befehl \(number)"]) }

    @Test func menuCommandCanBeAddedForAWebSite() {
        var d = document(file([bare]))!
        let added = d.addMenuCommand(mute, title: nil, symbol: nil, site: "youtube.com", toTile: 0)
        #expect(added)
        #expect(text(d).contains("{ \"aktion\": \"menü\", \"wert\": [\"Tab\", \"Website stummschalten\"], \"seite\": \"youtube.com\" }"))
        #expect(d.tiles[0].shortcuts[0].site == "youtube.com")
        check(d)
    }

    @Test func roomForNewTilesIsCountedPerSite() {
        var d = document(file([bare]))!
        for index in 0..<4 { d.addMenuCommand(command(index), title: nil, symbol: nil, toTile: 0) }
        for index in 4..<14 { d.addMenuCommand(command(index), title: nil, symbol: nil, site: "a.com", toTile: 0) }
        #expect(d.tiles[0].shortcuts.count == 14)
        let before = text(d)
        let moreForA = d.addMenuCommand(command(20), title: nil, symbol: nil, site: "a.com", toTile: 0)
        let moreGeneral = d.addMenuCommand(command(21), title: nil, symbol: nil, toTile: 0)
        #expect(!moreForA && !moreGeneral)
        #expect(text(d) == before)
        let forB = d.addMenuCommand(command(22), title: nil, symbol: nil, site: "b.com", toTile: 0)
        #expect(forB)
        #expect(d.tiles[0].shortcuts.count == 15)
        check(d)
    }

    @Test func settingChangingAndRemovingASite() {
        var d = document(file([handwritten]))!
        d.addMenuCommand(mute, title: nil, symbol: nil, toTile: 0)
        let set = d.setSite("netflix.com", at: 1, ofTile: 0)
        #expect(set)
        #expect(d.tiles[0].shortcuts[1].site == "netflix.com")
        let same = d.setSite("netflix.com", at: 1, ofTile: 0)
        #expect(!same)
        d.setSite("youtube.com", at: 1, ofTile: 0)
        #expect(text(d).contains("\"wert\": [\"Tab\", \"Website stummschalten\"], \"seite\": \"youtube.com\" }"))
        d.setSite(nil, at: 1, ofTile: 0)
        #expect(d.tiles[0].shortcuts[1].site == nil)
        #expect(text(d).contains("{ \"aktion\": \"menü\", \"wert\": [\"Tab\", \"Website stummschalten\"] }"))
        // Der von Hand geschriebene Eintrag bleibt, wie er war.
        #expect(text(d).contains("{ \"titel\": \"Zurück\", \"wert\": \"⌘+J\", \"seite\": \"YouTube.com\", \"notiz\": 1 }"))
        let outside = d.setSite("a.com", at: 9, ofTile: 0)
        #expect(!outside)
        check(d)
    }

    @Test func movingATileToAFullSiteIsRefused() {
        var d = document(file([bare]))!
        for index in 0..<4 { d.addMenuCommand(command(index), title: nil, symbol: nil, toTile: 0) }
        for index in 4..<14 { d.addMenuCommand(command(index), title: nil, symbol: nil, site: "a.com", toTile: 0) }
        d.addMenuCommand(command(30), title: nil, symbol: nil, site: "b.com", toTile: 0)
        let before = text(d)
        let toFullSite = d.setSite("a.com", at: 14, ofTile: 0)
        let toGeneral = d.setSite(nil, at: 14, ofTile: 0)
        #expect(!toFullSite && !toGeneral)
        #expect(text(d) == before)
        let toOtherSite = d.setSite("c.com", at: 14, ofTile: 0)
        #expect(toOtherSite)
        check(d)
    }
}
