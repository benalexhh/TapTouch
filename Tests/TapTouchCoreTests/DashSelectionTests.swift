import Foundation
import Testing
@testable import TapTouchCore

@Suite struct DashSelectionTests {
    let a = ShortcutInfo(id: "A", name: "TV an")
    let b = ShortcutInfo(id: "B", name: "Licht")
    let c = ShortcutInfo(id: "C", name: "Musik")

    func selection(_ shown: [ShortcutInfo], in available: [ShortcutInfo]) -> DashSelection {
        var s = DashSelection()
        for shortcut in shown { s.setShown(shortcut, true, in: available) }
        return s
    }

    func many(_ count: Int) -> [ShortcutInfo] {
        (0..<count).map { ShortcutInfo(id: "id\($0)", name: "Kurzbefehl \($0)") }
    }

    @Test func nothingIsShownAtFirst() {
        #expect(DashSelection().visible(in: [a, b]) == [])
        #expect(!DashSelection().isShown(a, in: [a, b]))
    }

    @Test func shownShortcutsAppearInOrderOfSwitchingOn() {
        let s = selection([b, a], in: [a, b, c])
        #expect(s.visible(in: [a, b, c]) == [b, a])
        #expect(s.isShown(a, in: [a, b, c]) && !s.isShown(c, in: [a, b, c]))
    }

    @Test func switchingOnTwiceShowsOnce() {
        var s = selection([a], in: [a])
        let ok1 = s.setShown(a, true, in: [a])
        #expect(ok1)
        #expect(s.visible(in: [a]) == [a])
    }

    @Test func switchingOffRemoves() {
        var s = selection([a, b], in: [a, b])
        s.setShown(a, false, in: [a, b])
        #expect(s.visible(in: [a, b]) == [b])
    }

    @Test func renamedShortcutStaysById() {
        let renamed = ShortcutInfo(id: "A", name: "Fernseher")
        #expect(selection([a], in: [a]).visible(in: [renamed, b]) == [renamed])
    }

    /// Zugeordnet wird nur über die Kennung (am Gerät gemessen: Sie übersteht das Umbenennen).
    /// Ein anderer Kurzbefehl mit demselben Namen wurde nie eingeblendet und darf nicht erscheinen.
    @Test func anotherShortcutWithTheSameNameIsNotAdopted() {
        let stranger = ShortcutInfo(id: "A2", name: "TV an")
        #expect(selection([a], in: [a]).visible(in: [b, stranger]) == [])
    }

    @Test func deletingAShownShortcutDoesNotBringUpItsHiddenNamesake() {
        let twin = ShortcutInfo(id: "A2", name: "TV an")
        var s = selection([a], in: [a, twin])
        s.sync(with: [twin])                  // a wurde gelöscht
        #expect(s.visible(in: [twin]) == [])
        #expect(!s.isShown(twin, in: [twin]))
    }

    @Test func deletedShortcutDisappearsButReturnsWithSameList() {
        let s = selection([a], in: [a])
        #expect(s.visible(in: []) == [])
        #expect(s.visible(in: [a]) == [a])
    }

    @Test func twoShortcutsWithSameNameAreNotConfused() {
        let twin = ShortcutInfo(id: "A2", name: "TV an")
        #expect(selection([a], in: [twin, a]).visible(in: [twin, a]) == [a])
        #expect(selection([twin], in: [twin, a]).visible(in: [a, twin]) == [twin])
    }

    @Test func limitIsTwenty() {
        let all = many(21)
        var s = selection(Array(all.prefix(20)), in: all)
        let ok2 = s.setShown(all[20], true, in: all)
        #expect(!ok2)
        #expect(s.visible(in: all).count == 20)
        #expect(!s.isShown(all[20], in: all))
    }

    @Test func missingEntriesDoNotCountTowardLimit() {
        let all = many(25)
        var s = selection(Array(all.prefix(20)), in: all)
        // Fünf der zwanzig eingeblendeten gibt es gerade nicht.
        let now = Array(all.dropFirst(5))
        #expect(s.visible(in: now).count == 15)
        let ok3 = s.setShown(all[20], true, in: now)
        #expect(ok3)
        #expect(s.visible(in: now).count == 16)
    }

    @Test func changingSelectionDropsMissingEntries() {
        var s = selection([a, b], in: [a, b])
        s.setShown(c, true, in: [b, c])       // a fehlt gerade
        #expect(s.visible(in: [a, b, c]) == [b, c])
    }

    @Test func moveReordersVisible() {
        var s = selection([a, b, c], in: [a, b, c])
        s.move(from: 2, to: 0, in: [a, b, c])
        #expect(s.visible(in: [a, b, c]) == [c, a, b])
        s.move(from: 0, to: 2, in: [a, b, c])
        #expect(s.visible(in: [a, b, c]) == [a, b, c])
    }

    @Test func moveWithIndexOutOfRangeChangesNothing() {
        var s = selection([a, b], in: [a, b])
        s.move(from: 5, to: 0, in: [a, b])
        s.move(from: 0, to: 7, in: [a, b])
        #expect(s.visible(in: [a, b]) == [a, b])
    }

    @Test func moveKeepsMissingEntriesRemembered() {
        var s = selection([a, b, c], in: [a, b, c])
        s.move(from: 1, to: 0, in: [a, c])    // b fehlt gerade; sichtbar sind [a, c]
        #expect(s.visible(in: [a, c]) == [c, a])
        #expect(Set(s.visible(in: [a, b, c])) == [a, b, c])
    }

    @Test func syncRemembersTheCurrentName() throws {
        var s = selection([a], in: [a])
        s.sync(with: [ShortcutInfo(id: "A", name: "Fernseher")])
        let stored = String(decoding: try JSONEncoder().encode(s), as: UTF8.self)
        #expect(stored.contains("Fernseher") && !stored.contains("TV an"))
    }

    @Test func syncWithEmptyListKeepsTheSelection() {
        var s = selection([a], in: [a])
        s.sync(with: [])
        #expect(s.visible(in: [a]) == [a])
    }

    @Test func survivesEncodingAndDecoding() throws {
        let s = selection([b, a], in: [a, b])
        let decoded = try JSONDecoder().decode(DashSelection.self, from: JSONEncoder().encode(s))
        #expect(decoded == s)
        #expect(decoded.visible(in: [a, b]) == [b, a])
    }
}
