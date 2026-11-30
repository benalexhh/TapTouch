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
        let added = d.addApp(bundleID: "com.apple.Notes", title: "Notizen")
        #expect(added)
        #expect(d.tiles.count == 11)
        #expect(d.tiles.last == ControlTile(title: "Notizen", symbol: nil, action: .app(bundleID: "com.apple.Notes")))
        #expect(d.containsApp(bundleID: "com.apple.Notes"))
    }

    @Test func addAppRefusesDuplicates() {
        var d = standard
        let again = d.addApp(bundleID: "com.apple.safari", title: "Safari")
        #expect(!again)
        #expect(d.tiles.count == 10)
    }

    @Test func addAppRefusesBeyondFifteen() {
        var d = standard
        for index in 0..<5 {
            let added = d.addApp(bundleID: "test.app\(index)", title: "App \(index)")
            #expect(added)
        }
        let tooMany = d.addApp(bundleID: "test.one.more", title: "Zu viel")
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
        d.addApp(bundleID: "com.apple.Notes", title: "Notizen")
        d.move(from: 10, to: 0)
        d.remove(at: 3)
        let parsed = ControlConfig.parse(d.fileData(), texts: Texts(language: .german))
        #expect(parsed.config?.tiles == d.tiles)
        #expect(parsed.config?.problems == [])
        #expect(ControlDocument(data: d.fileData())?.tiles == d.tiles)
    }

    @Test func unknownFieldsSurviveWriting() {
        var d = document(file(["{ \"titel\": \"Safari\", \"notiz\": \"x\", \"farbe\": 3, \"aktion\": \"app\", \"wert\": \"com.apple.Safari\" }"]))!
        d.addApp(bundleID: "com.apple.Notes", title: "Notizen")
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
        var d = document(file([]))!
        d.addApp(bundleID: "test.app", title: "A \"B\" /C\\D")
        #expect(text(d).contains("/C"))
        #expect(!text(d).contains("\\/"))
        #expect(ControlDocument(data: d.fileData())?.tiles.first?.title == "A \"B\" /C\\D")
    }

    @Test func emptyDocumentWritesAnEmptyList() {
        #expect(ControlConfig.parse(document(file([]))!.fileData(), texts: Texts(language: .german)).config?.tiles == [])
    }
}
