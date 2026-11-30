import Testing
@testable import TapTouchCore

@Suite struct BrowserAddressTests {
    /// Nur Safari braucht die Suche nach dem Adressfeld; bei allen anderen Programmen wäre sie
    /// jede Sekunde vergebliche Arbeit.
    @Test(arguments: [("com.apple.Safari", true), ("COM.APPLE.safari", true), ("com.apple.SafariTechnologyPreview", true),
                      ("com.google.Chrome", false), ("com.apple.finder", false), ("com.apple.SafariX", false), ("", false)])
    func onlySafariIsAskedThroughItsAddressField(bundleID: String, expected: Bool) {
        #expect(BrowserAddress.usesAddressField(bundleID: bundleID) == expected)
    }

    @Test func addressFieldNamesTheSite() {
        #expect(BrowserAddress.host(fieldValue: "https://www.youtube.com/watch?v=1", fieldHasCursor: false) == "youtube.com")
        #expect(BrowserAddress.host(fieldValue: "example.com", fieldHasCursor: false) == "example.com")
    }

    /// Solange der Cursor im Feld steht, zeigt es, was getippt wird, nicht die offene Seite.
    @Test func addressFieldWithTheCursorNamesNothing() {
        #expect(BrowserAddress.host(fieldValue: "youtube.com", fieldHasCursor: true) == nil)
        #expect(BrowserAddress.host(fieldValue: "https://www.youtube.com/", fieldHasCursor: true) == nil)
    }

    @Test func unreadableFieldNamesNothing() {
        #expect(BrowserAddress.host(fieldValue: nil, fieldHasCursor: false) == nil)
        #expect(BrowserAddress.host(fieldValue: "", fieldHasCursor: false) == nil)
        #expect(BrowserAddress.host(fieldValue: "wetter hamburg", fieldHasCursor: false) == nil)
    }
}
