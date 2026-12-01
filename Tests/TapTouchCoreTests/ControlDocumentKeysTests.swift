import Foundation
import Testing
@testable import TapTouchCore

@Suite struct ControlDocumentKeysTests {
    func document(_ tiles: [String]) -> ControlDocument {
        ControlDocument(data: Data("{ \"kacheln\": [\(tiles.joined(separator: ","))] }".utf8))!
    }
    func text(_ document: ControlDocument) -> String { String(decoding: document.fileData(), as: UTF8.self) }
    func combo(_ text: String) -> KeyCombo { KeyCombo(parsing: text)! }

    let mail = "{ \"aktion\": \"app\", \"wert\": \"com.apple.mail\" }"
    let shot = "{ \"symbol\": \"camera\", \"aktion\": \"tasten\", \"wert\": \"CMD+Shift+3\", \"eigenes\": 7 }"
    let lock = "{ \"aktion\": \"tasten\", \"wert\": \"ctrl+cmd+q\" }"
    func safari(_ shortcuts: [String]) -> String {
        "{ \"aktion\": \"app\", \"wert\": \"com.apple.Safari\", \"kacheln\": [\(shortcuts.joined(separator: ","))] }"
    }
    let back = "{ \"titel\": \"Zurück\", \"aktion\": \"tasten\", \"wert\": \"J\", \"seite\": \"youtube.com\", \"eigenes\": 7 }"
    let forward = "{ \"aktion\": \"tasten\", \"wert\": \"l\", \"seite\": \"youtube.com\" }"
    let reload = "{ \"aktion\": \"menü\", \"wert\": [\"Darstellung\", \"Neu laden\"], \"tasten\": \"cmd+r\" }"
    func filler(_ count: Int, site: String) -> [String] {
        (0..<count).map { "{ \"aktion\": \"tasten\", \"wert\": \"f\($0 % 12 + 1)\", \"titel\": \"T\($0)\", \"seite\": \"\(site)\" }" }
    }

    // MARK: Hauptseite, anlegen

    @Test func aKeyTileIsAppendedToTheMainPage() {
        var d = document([mail])
        let result = d.addKeys(combo("alt+cmd+d"), title: " Dock ", symbol: "dock.rectangle")
        #expect(result == .saved)
        #expect(d.tiles.last == ControlTile(title: "Dock", symbol: "dock.rectangle", action: .keys(combo("alt+cmd+d"))))
        #expect(text(d).contains("{ \"titel\": \"Dock\", \"symbol\": \"dock.rectangle\", \"aktion\": \"tasten\", \"wert\": \"alt+cmd+d\" }"))
    }

    @Test func withoutNameAndSymbolTheFieldsAreLeftOut() {
        var d = document([mail])
        let result = d.addKeys(combo("j"), title: "", symbol: nil)
        #expect(result == .saved)
        #expect(text(d).contains("{ \"aktion\": \"tasten\", \"wert\": \"j\" }"))
    }

    @Test func aFullMainPageRefuses() {
        let tiles = (0..<ControlLayout.maxTiles).map { "{ \"aktion\": \"app\", \"wert\": \"a.b\($0)\" }" }
        var d = document(tiles)
        let before = text(d)
        let result = d.addKeys(combo("j"), title: nil, symbol: nil)
        #expect(result == .full)
        #expect(text(d) == before)
    }

    @Test func theSameCombinationTwiceOnTheMainPageRefuses() {
        var d = document([mail, shot])
        let before = text(d)
        let result = d.addKeys(combo("shift+cmd+3"), title: "Foto", symbol: nil)
        #expect(result == .duplicate)
        #expect(text(d) == before)
    }

    // MARK: Seite eines Programms, anlegen

    @Test func aKeyTileIsAddedToAnAppPageWithItsSite() {
        var d = document([safari([back])])
        let result = d.addKeys(combo("k"), title: "Pause", symbol: nil, site: "youtube.com", toTile: 0)
        #expect(result == .saved)
        #expect(d.tiles[0].shortcuts.last == ControlTile(title: "Pause", symbol: nil, action: .keys(combo("k")), site: "youtube.com"))
        #expect(text(d).contains("{ \"titel\": \"Pause\", \"aktion\": \"tasten\", \"wert\": \"k\", \"seite\": \"youtube.com\" }"))
    }

    @Test func anAppWithoutAPageGetsOne() {
        var d = document([mail])
        let result = d.addKeys(combo("cmd+n"), title: nil, symbol: nil, site: nil, toTile: 0)
        #expect(result == .saved)
        #expect(d.tiles[0].shortcuts.count == 1)
    }

    @Test func sameCombinationAndSameSiteRefuses() {
        var d = document([safari([back])])
        let before = text(d)
        let result = d.addKeys(combo("j"), title: "Anders", symbol: nil, site: "youtube.com", toTile: 0)
        #expect(result == .duplicate)
        #expect(text(d) == before)
    }

    @Test func sameCombinationForAnotherSiteOrNoneIsFine() {
        var d = document([safari([back])])
        let other = d.addKeys(combo("j"), title: nil, symbol: nil, site: "vimeo.com", toTile: 0)
        let general = d.addKeys(combo("j"), title: nil, symbol: nil, site: nil, toTile: 0)
        #expect(other == .saved)
        #expect(general == .saved)
        #expect(d.tiles[0].shortcuts.count == 3)
    }

    @Test func aPageFullForTheSiteRefuses() {
        var d = document([safari(filler(ControlLayout.maxPageShortcuts, site: "youtube.com"))])
        let before = text(d)
        let full = d.addKeys(combo("k"), title: nil, symbol: nil, site: "youtube.com", toTile: 0)
        #expect(full == .full)
        #expect(text(d) == before)
        let elsewhere = d.addKeys(combo("k"), title: nil, symbol: nil, site: "vimeo.com", toTile: 0)
        #expect(elsewhere == .saved)
    }

    @Test func onlyAppsHavePages() {
        var d = document([mail, lock])
        let notAnApp = d.addKeys(combo("k"), title: nil, symbol: nil, site: nil, toTile: 1)
        let outOfRange = d.addKeys(combo("k"), title: nil, symbol: nil, site: nil, toTile: 5)
        #expect(notAnApp == .missing)
        #expect(outOfRange == .missing)
    }

    // MARK: Seite eines Programms, bearbeiten

    @Test func changingTheCombinationWritesOnlyTheValue() {
        var d = document([safari([back, forward])])
        let result = d.editShortcut(at: 0, ofTile: 0, title: "Zurück", symbol: nil, keys: combo("shift+j"),
                                    alternates: nil, site: "youtube.com")
        #expect(result == .saved)
        #expect(d.tiles[0].shortcuts[0].action == .keys(combo("shift+j")))
        #expect(text(d).contains("{ \"titel\": \"Zurück\", \"aktion\": \"tasten\", \"wert\": \"shift+j\", \"seite\": \"youtube.com\", \"eigenes\": 7 }"))
    }

    @Test func aHandWrittenValueStaysWhileTheCombinationIsTheSame() {
        var d = document([safari([back, forward])])
        let result = d.editShortcut(at: 0, ofTile: 0, title: "Neu", symbol: "gobackward", keys: combo("j"),
                                    alternates: nil, site: "youtube.com")
        #expect(result == .saved)
        #expect(text(d).contains("\"wert\": \"J\""))
        #expect(text(d).contains("\"titel\": \"Neu\", \"symbol\": \"gobackward\""))
    }

    @Test func anEditThatWouldDuplicateSavesNothingAtAll() {
        var d = document([safari([back, forward])])
        let before = text(d)
        let result = d.editShortcut(at: 0, ofTile: 0, title: "Ganz neu", symbol: "star", keys: combo("l"),
                                    alternates: nil, site: "youtube.com")
        #expect(result == .duplicate)
        #expect(text(d) == before)
    }

    @Test func movingToASiteWhereTheCombinationExistsIsADuplicateToo() {
        let general = "{ \"aktion\": \"tasten\", \"wert\": \"l\" }"
        var d = document([safari([forward, general])])
        let result = d.editShortcut(at: 1, ofTile: 0, title: nil, symbol: nil, keys: nil, alternates: nil,
                                    site: "youtube.com")
        #expect(result == .duplicate)
    }

    @Test func aMenuCommandMovedToAFullSiteSavesNothingAtAll() {
        let elsewhere = "{ \"aktion\": \"menü\", \"wert\": [\"Darstellung\", \"Neu laden\"], \"seite\": \"vimeo.com\" }"
        var d = document([safari(filler(ControlLayout.maxPageShortcuts, site: "youtube.com") + [elsewhere])])
        let before = text(d)
        let result = d.editShortcut(at: ControlLayout.maxPageShortcuts, ofTile: 0, title: "Umbenannt", symbol: nil,
                                    keys: nil, alternates: nil, site: "youtube.com")
        #expect(result == .full)
        #expect(text(d) == before)
    }

    @Test func aFileThatAlreadyHoldsDuplicatesCanStillBeRenamed() {
        var d = document([safari([forward, forward])])
        let result = d.editShortcut(at: 1, ofTile: 0, title: "Vor", symbol: nil, keys: combo("l"), alternates: nil,
                                    site: "youtube.com")
        #expect(result == .saved)
        #expect(d.tiles[0].shortcuts[1].title == "Vor")
    }

    @Test func anEditWithoutChangesIsUnchanged() {
        var d = document([safari([back, reload])])
        let keys = d.editShortcut(at: 0, ofTile: 0, title: "Zurück", symbol: nil, keys: combo("j"), alternates: nil,
                                  site: "youtube.com")
        let menu = d.editShortcut(at: 1, ofTile: 0, title: nil, symbol: nil, keys: nil, alternates: [], site: nil)
        #expect(keys == .unchanged)
        #expect(menu == .unchanged)
    }

    @Test func aMenuCommandKeepsItsEditing() {
        var d = document([safari([reload])])
        let result = d.editShortcut(at: 0, ofTile: 0, title: "Laden", symbol: nil, keys: nil,
                                    alternates: ["Laden stoppen"], site: "example.com")
        #expect(result == .saved)
        let tile = d.tiles[0].shortcuts[0]
        #expect(tile.title == "Laden")
        #expect(tile.site == "example.com")
        #expect(tile.action == .menu(MenuPath(names: ["Darstellung", "Neu laden"], alternates: ["Laden stoppen"],
                                              fallback: combo("cmd+r"))))
    }

    @Test func aMenuCommandDoesNotTakeAKeyCombination() {
        var d = document([safari([reload])])
        let result = d.editShortcut(at: 0, ofTile: 0, title: nil, symbol: nil, keys: combo("k"), alternates: nil, site: nil)
        #expect(result == .missing)
    }

    @Test func editingWhatIsNotThereIsMissing() {
        var d = document([safari([back]), mail])
        let noShortcut = d.editShortcut(at: 3, ofTile: 0, title: nil, symbol: nil, keys: nil, alternates: nil, site: nil)
        let noPage = d.editShortcut(at: 0, ofTile: 1, title: nil, symbol: nil, keys: nil, alternates: nil, site: nil)
        #expect(noShortcut == .missing)
        #expect(noPage == .missing)
    }

    // MARK: Hauptseite, bearbeiten

    @Test func aMainPageKeyTileCanBeChanged() {
        var d = document([mail, shot])
        let result = d.editKeyTile(at: 1, title: "Foto", symbol: "camera", keys: combo("shift+cmd+4"))
        #expect(result == .saved)
        #expect(d.tiles[1] == ControlTile(title: "Foto", symbol: "camera", action: .keys(combo("shift+cmd+4"))))
        #expect(text(d).contains("{ \"titel\": \"Foto\", \"symbol\": \"camera\", \"aktion\": \"tasten\", \"wert\": \"shift+cmd+4\", \"eigenes\": 7 }"))
    }

    @Test func aMainPageValueStaysWhileTheCombinationIsTheSame() {
        var d = document([mail, shot])
        let result = d.editKeyTile(at: 1, title: "Foto", symbol: "camera", keys: combo("cmd+shift+3"))
        #expect(result == .saved)
        #expect(text(d).contains("\"wert\": \"CMD+Shift+3\""))
    }

    @Test func aMainPageEditThatWouldDuplicateSavesNothingAtAll() {
        var d = document([shot, lock])
        let before = text(d)
        let result = d.editKeyTile(at: 1, title: "Neu", symbol: nil, keys: combo("cmd+shift+3"))
        #expect(result == .duplicate)
        #expect(text(d) == before)
    }

    @Test func aMainPageWithDuplicatesCanStillBeRenamed() {
        var d = document([lock, lock])
        let result = d.editKeyTile(at: 1, title: "Sperren", symbol: nil, keys: combo("ctrl+cmd+q"))
        #expect(result == .saved)
    }

    @Test func onlyKeyTilesAreEditedOnTheMainPage() {
        var d = document([mail, lock])
        let app = d.editKeyTile(at: 0, title: "X", symbol: nil, keys: combo("k"))
        let outOfRange = d.editKeyTile(at: 7, title: "X", symbol: nil, keys: combo("k"))
        let same = d.editKeyTile(at: 1, title: nil, symbol: nil, keys: combo("ctrl+cmd+q"))
        #expect(app == .missing)
        #expect(outOfRange == .missing)
        #expect(same == .unchanged)
    }
}
