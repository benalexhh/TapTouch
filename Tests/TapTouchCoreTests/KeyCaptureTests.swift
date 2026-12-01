import Foundation
import Testing
@testable import TapTouchCore

@Suite struct KeyCaptureTests {
    @Test func withoutARecordingEveryKeyPasses() {
        var capture = KeyCapture()
        let verdict = capture.keyDown(isRepeat: false)
        #expect(verdict == .pass)
        #expect(!capture.isActive)
    }

    @Test func theFirstKeyPressIsCaptured() {
        var capture = KeyCapture()
        capture.start()
        #expect(capture.isRecording)
        let verdict = capture.keyDown(isRepeat: false)
        #expect(verdict == .capture)
        #expect(!capture.isRecording)
    }

    @Test func aKeyHeldSinceBeforeTheRecordingIsSwallowedAndDoesNotEndIt() {
        var capture = KeyCapture()
        capture.start()
        let verdict = capture.keyDown(isRepeat: true)
        #expect(verdict == .swallow)
        #expect(capture.isRecording)
    }

    @Test func theCapturedKeyHeldDownDoesNotReachTheWindow() {
        var capture = KeyCapture()
        capture.start()
        _ = capture.keyDown(isRepeat: false)
        let first = capture.keyDown(isRepeat: true)
        let second = capture.keyDown(isRepeat: true)
        #expect(first == .swallow)
        #expect(second == .swallow)
        #expect(capture.isActive)
    }

    @Test func releasingTheKeyEndsTheSwallowing() {
        var capture = KeyCapture()
        capture.start()
        _ = capture.keyDown(isRepeat: false)
        capture.keyReleased()
        #expect(!capture.isActive)
        let next = capture.keyDown(isRepeat: false)
        #expect(next == .pass)
    }

    @Test func aFreshKeyPressAfterTheCaptureGoesToTheWindow() {
        var capture = KeyCapture()
        capture.start()
        _ = capture.keyDown(isRepeat: false)
        let next = capture.keyDown(isRepeat: false)
        #expect(next == .pass)
        #expect(!capture.isActive)
    }

    @Test func releasingAKeyWhileRecordingKeepsRecording() {
        var capture = KeyCapture()
        capture.start()
        capture.keyReleased()
        #expect(capture.isRecording)
    }

    @Test func stoppingEndsEverything() {
        var capture = KeyCapture()
        capture.start()
        capture.stop()
        #expect(!capture.isActive)
        let verdict = capture.keyDown(isRepeat: false)
        #expect(verdict == .pass)
    }
}

@Suite struct KeyFieldMinorTests {
    func document(_ tiles: [String]) -> ControlDocument {
        ControlDocument(data: Data("{ \"kacheln\": [\(tiles.joined(separator: ","))] }".utf8))!
    }

    @Test func aSharpSKeepsItsName() {
        #expect(Texts(language: .german).keyName("ß") == "ß")
        #expect(Texts(language: .german).notation(for: KeyCombo(modifiers: [.command], key: "ß")) == "⌘ß")
        #expect(Texts(language: .german).keyName("ö") == "Ö")
    }

    @Test func savingAHandWrittenMainTileUnchangedIsNoChange() {
        var d = document(["{ \"titel\": \" Sperren \", \"symbol\": \"\", \"aktion\": \"tasten\", \"wert\": \"ctrl+cmd+q\" }"])
        let tile = d.tiles[0]
        let before = String(decoding: d.fileData(), as: UTF8.self)
        let result = d.editKeyTile(at: 0, title: tile.title, symbol: tile.symbol, keys: KeyCombo(parsing: "ctrl+cmd+q")!)
        #expect(result == .unchanged)
        #expect(String(decoding: d.fileData(), as: UTF8.self) == before)
    }

    @Test func savingAHandWrittenPageTileUnchangedIsNoChange() {
        var d = document(["{ \"aktion\": \"app\", \"wert\": \"com.apple.Safari\", \"kacheln\": [{ \"titel\": \" Pause \", \"symbol\": \"\", \"wert\": \"k\" }] }"])
        let tile = d.tiles[0].shortcuts[0]
        let before = String(decoding: d.fileData(), as: UTF8.self)
        let result = d.editShortcut(at: 0, ofTile: 0, title: tile.title, symbol: tile.symbol, keys: nil,
                                    alternates: nil, site: tile.site)
        #expect(result == .unchanged)
        #expect(String(decoding: d.fileData(), as: UTF8.self) == before)
    }

    @Test func aKeyTheLayoutCannotSendMayStayButNotBeChanged() {
        let old = KeyCombo(modifiers: [.command], key: "ö")
        let changed = KeyCombo(modifiers: [.command, .shift], key: "ö")
        #expect(KeyEntry.mayUse(old, initial: old) { _ in false })
        #expect(!KeyEntry.mayUse(changed, initial: old) { _ in false })
        #expect(KeyEntry.mayUse(changed, initial: old) { _ in true })
        #expect(!KeyEntry.mayUse(old, initial: nil) { _ in false })
    }
}
