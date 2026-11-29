import Testing
@testable import TapTouchCore

@Suite struct ShortcutListTests {
    let idA = "BDF26F86-663E-4FAA-96A1-26C7E5C4A17A"
    let idB = "11111111-2222-3333-4444-555555555555"

    @Test func parsesNameAndIdentifier() {
        #expect(ShortcutList.parse("ein Test (\(idA))\n") == [ShortcutInfo(id: idA, name: "ein Test")])
    }

    @Test func nameMayContainParenthesesEmojiAndUmlauts() {
        #expect(ShortcutList.parse("Licht (Büro) 💡 (\(idB))").first?.name == "Licht (Büro) 💡")
    }

    @Test func sameNameTwiceStaysTwoEntries() {
        let parsed = ShortcutList.parse("TV (\(idA))\nTV (\(idB))\n")
        #expect(parsed == [ShortcutInfo(id: idA, name: "TV"), ShortcutInfo(id: idB, name: "TV")])
    }

    @Test func emptyOutputIsEmpty() {
        #expect(ShortcutList.parse("") == [])
        #expect(ShortcutList.parse("\n\n") == [])
    }

    @Test func linesWithoutIdentifierAreSkipped() {
        #expect(ShortcutList.parse("nur ein Name\nName (keine-kennung)\n (\(idA))\n") == [])
    }

    @Test func keepsOrderOfOutput() {
        #expect(ShortcutList.parse("Z (\(idB))\nA (\(idA))").map(\.name) == ["Z", "A"])
    }

    @Test func toleratesWindowsLineEndingsAndSpaces() {
        #expect(ShortcutList.parse("  TV an  (\(idA))  \r\n") == [ShortcutInfo(id: idA, name: "TV an")])
    }
}
