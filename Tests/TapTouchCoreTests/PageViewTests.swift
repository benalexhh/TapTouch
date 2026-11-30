import Testing
@testable import TapTouchCore

@Suite struct PageViewTests {
    func key(_ name: String, site: String? = nil) -> ControlTile {
        ControlTile(title: name, symbol: nil, action: .keys(KeyCombo(modifiers: [], key: "j")), site: site)
    }
    /// Stellen: 0 allgemein, 1 YouTube, 2 allgemein, 3 Maps, 4 YouTube Music, 5 YouTube
    var page: [ControlTile] {
        [key("a"), key("yt1", site: "youtube.com"), key("b"), key("maps", site: "google.com"),
         key("music", site: "music.youtube.com"), key("yt2", site: "youtube.com")]
    }

    @Test(arguments: [("youtube.com", true), ("music.youtube.com", true), ("a.b.youtube.com", true),
                      ("notyoutube.com", false), ("youtube.com.evil.example", false), ("youtube.co", false),
                      ("com", false), ("", false), ("outube.com", false)])
    func hostMatchesSite(host: String, expected: Bool) {
        #expect(PageView.matches(host: host, site: "youtube.com") == expected)
    }

    @Test func emptySiteMatchesNothing() {
        #expect(!PageView.matches(host: "youtube.com", site: ""))
        #expect(!PageView.matches(host: "", site: ""))
    }

    @Test func withoutACurrentSiteOnlyGeneralTilesShow() {
        #expect(PageView.visible(page, onSite: nil) == [0, 2])
    }

    @Test func tilesOfTheCurrentSiteFollowTheGeneralOnes() {
        #expect(PageView.visible(page, onSite: "youtube.com") == [0, 2, 1, 5])
        #expect(PageView.visible(page, onSite: "google.com") == [0, 2, 3])
    }

    @Test func aForeignSiteShowsOnlyGeneralTiles() {
        #expect(PageView.visible(page, onSite: "apple.com") == [0, 2])
    }

    @Test func nestedSitesShowTogetherInFileOrder() {
        #expect(PageView.visible(page, onSite: "music.youtube.com") == [0, 2, 1, 4, 5])
    }

    @Test func generalTilesKeepTheirPlacesOnEverySite() {
        for site in [nil, "youtube.com", "google.com", "music.youtube.com", "apple.com"] as [String?] {
            #expect(Array(PageView.visible(page, onSite: site).prefix(2)) == [0, 2])
        }
    }

    @Test func knowsWhetherAPageHasSiteTiles() {
        #expect(PageView.hasSiteTiles(page))
        #expect(!PageView.hasSiteTiles([key("a"), key("b")]))
        #expect(!PageView.hasSiteTiles([]))
    }

    @Test func roomIsCountedPerSite() {
        let general = (0..<4).map { key("g\($0)") }
        let a = (0..<10).map { key("a\($0)", site: "a.com") }
        let page = general + a
        #expect(!PageView.canAdd(site: "a.com", to: page))
        #expect(PageView.canAdd(site: "b.com", to: page))
        #expect(!PageView.canAdd(site: nil, to: page))
        #expect(!PageView.canAdd(site: "x.a.com", to: page))
        #expect(PageView.canAdd(site: "a.com", to: Array(page.dropLast())))
        #expect(PageView.canAdd(site: nil, to: Array(page.dropLast())))
    }

    @Test func roomWithoutSites() {
        let thirteen = (0..<13).map { key("g\($0)") }
        #expect(PageView.canAdd(site: nil, to: thirteen))
        #expect(PageView.canAdd(site: "a.com", to: thirteen))
        #expect(!PageView.canAdd(site: nil, to: thirteen + [key("x")]))
        #expect(!PageView.canAdd(site: "a.com", to: thirteen + [key("x")]))
    }
}
