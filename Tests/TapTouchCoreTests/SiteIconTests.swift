import Foundation
import Testing
@testable import TapTouchCore

@Suite struct SiteIconTests {
    @Test(arguments: [
        ("youtube.com", "youtube.com"),
        ("WWW.YouTube.com", "youtube.com"),
        (" youtube.com ", "youtube.com"),
        ("https://www.youtube.com/watch?v=1", "youtube.com"),
        ("http://m.youtube.com:8080/x", "m.youtube.com"),
        ("youtube.com/..", "youtube.com"),
        ("music.apple.com", "music.apple.com"),
    ])
    func readsTheHost(text: String, expected: String) {
        #expect(SiteIcon.host(from: text) == expected)
    }

    @Test(arguments: ["", "   ", "obsidian://x", "kein name", "https:///x", "../x", "localhost", "ex ample.com",
                      "https://www.", ".com", "a..b", "-a.com", "a_b.com", "ftp://example.com", "a.b/../../c d"])
    func rejectsWhatIsNoHost(text: String) {
        #expect(SiteIcon.host(from: text) == nil)
    }

    @Test func fileNameForAHost() {
        #expect(SiteIcon.fileName(for: "youtube.com") == "youtube.com.png")
    }

    @Test(arguments: ["../../etc", "a/b", "ÄÖ.de", String(repeating: "a", count: 300), "...", "", "/", "..", "a\\b", "x\0y"])
    func fileNameIsAlwaysHarmless(host: String) {
        let name = SiteIcon.fileName(for: host)
        #expect(name.hasSuffix(".png"))
        #expect(name.count > 4 && name.count <= 104)
        let stem = name.dropLast(4)
        #expect(stem.allSatisfy { "abcdefghijklmnopqrstuvwxyz0123456789.-".contains($0) })
        #expect(!stem.allSatisfy { $0 == "." })
        #expect(!stem.hasPrefix("."))
    }

    @Test func addresses() {
        #expect(SiteIcon.homepage(of: "youtube.com")?.absoluteString == "https://youtube.com/")
        #expect(SiteIcon.fallback(for: "youtube.com")?.absoluteString == "https://youtube.com/favicon.ico")
    }

    @Test func picksTheLargestIconNamedOnTheHomepage() {
        let html = """
        <html><head>
        <link rel="stylesheet" href="/s.css">
        <link rel="icon" sizes="32x32" href="/a.png">
        <LINK HREF='https://cdn.example.net/t.png' REL='apple-touch-icon'>
        <link rel="shortcut icon" href="f.ico">
        <link href="//s.example.com/i.svg" sizes="any" rel="icon">
        <link rel="icon" href="http://x.example/y.png">
        <link rel="icon" href="data:image/png;base64,AAAA">
        <link rel="icon" href="javascript:alert(1)">
        <link rel="icon" sizes="16x16 64x64" href="/multi.ico">
        </head></html>
        """
        let found = SiteIcon.candidates(inHTML: html, base: URL(string: "https://example.com/start/")!)
        #expect(found.map(\.absoluteString) == [
            "https://s.example.com/i.svg",
            "https://cdn.example.net/t.png",
            "https://example.com/multi.ico",
            "https://example.com/a.png",
            "https://example.com/start/f.ico",
        ])
    }

    @Test func noIconsNamed() {
        let base = URL(string: "https://example.com/")!
        #expect(SiteIcon.candidates(inHTML: "<html><body>Hallo</body></html>", base: base) == [])
        #expect(SiteIcon.candidates(inHTML: "", base: base) == [])
        #expect(SiteIcon.candidates(inHTML: "<link rel=\"icon\">", base: base) == [])
        #expect(SiteIcon.candidates(inHTML: "<link rel=\"icon\" href=\"\">", base: base) == [])
        #expect(SiteIcon.candidates(inHTML: "<link rel=icon href=/x.png", base: base) == [])
    }

    @Test func unquotedAttributes() {
        let found = SiteIcon.candidates(inHTML: "<link rel=icon href=/x.png>", base: URL(string: "https://example.com/")!)
        #expect(found.map(\.absoluteString) == ["https://example.com/x.png"])
    }

    // MARK: Aus der Prüfung

    /// Eine überlange Marke darf die Suche nicht aufhalten: Sie wird übergangen.
    @Test func overlongTagsAreSkipped() {
        let base = URL(string: "https://example.com/")!
        let padded = "<link rel=\"icon\" href=\"/big.png\" data-x=\"" + String(repeating: "a", count: 5000) + "\">"
        let html = padded + "<link rel=\"icon\" href=\"/ok.png\">" + "<link " + String(repeating: "a", count: 200_000) + ">"
        let clock = ContinuousClock()
        var found: [URL] = []
        let elapsed = clock.measure { found = SiteIcon.candidates(inHTML: html, base: base) }
        #expect(found.map(\.absoluteString) == ["https://example.com/ok.png"])
        #expect(elapsed < .seconds(1))
    }

    @Test(arguments: ["192.168.1.1", "10.0.0.1", "https://127.0.0.1/x", "1.2", "example.123"])
    func numericHostsAreNoSites(text: String) {
        #expect(SiteIcon.host(from: text) == nil)
    }

    @Test(arguments: [
        ("https://cdn.example.net/t.png", true), ("https://example.com:8443/a.ico", true),
        ("http://example.com/a.png", false), ("https://localhost/a.png", false),
        ("https://192.168.1.1/a.png", false), ("https://[::1]/a.png", false),
        ("file:///etc/passwd", false), ("https://printer/a.png", false), ("data:image/png;base64,AAAA", false),
    ])
    func onlyPublicLookingHTTPSAddressesAreFetched(address: String, expected: Bool) {
        #expect(SiteIcon.isFetchable(URL(string: address)!) == expected)
    }

    @Test func iconsOnLocalHostsAreNotCandidates() {
        let html = """
        <link rel="icon" sizes="512x512" href="https://localhost:8080/a.png">
        <link rel="icon" sizes="256x256" href="https://192.168.1.1/b.png">
        <link rel="icon" href="/ok.png">
        """
        let found = SiteIcon.candidates(inHTML: html, base: URL(string: "https://example.com/")!)
        #expect(found.map(\.absoluteString) == ["https://example.com/ok.png"])
    }
}
