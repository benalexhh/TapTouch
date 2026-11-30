import Testing
@testable import TapTouchCore

@Suite struct ControlPagesTests {
    let j = KeyCombo(modifiers: [], key: "j")
    let l = KeyCombo(modifiers: [], key: "l")
    func keys(_ combo: KeyCombo) -> ControlTile { ControlTile(title: nil, symbol: nil, action: .keys(combo)) }
    func app(_ id: String, _ shortcuts: [KeyCombo] = []) -> ControlTile {
        ControlTile(title: nil, symbol: nil, action: .app(bundleID: id), shortcuts: shortcuts.map(keys))
    }
    var tiles: [ControlTile] { [app("com.apple.Safari"), app("com.google.Chrome", [j, l]), keys(j)] }

    @Test func mainPageTaps() {
        let pages = ControlPages()
        #expect(pages.openTile(in: tiles) == nil)
        #expect(pages.slotCount(in: tiles) == 3)
        #expect(pages.tap(slot: 0, in: tiles) == .tile(0))
        #expect(pages.tap(slot: 1, in: tiles) == .openPage(tile: 1, bundleID: "com.google.Chrome"))
        #expect(pages.tap(slot: 2, in: tiles) == .tile(2))
        #expect(pages.tap(slot: 3, in: tiles) == nil)
        #expect(pages.tap(slot: -1, in: tiles) == nil)
    }

    @Test func openPageTaps() {
        var pages = ControlPages()
        pages.open(bundleID: "COM.GOOGLE.chrome")
        #expect(pages.openTile(in: tiles) == 1)
        #expect(pages.slotCount(in: tiles) == 3)
        #expect(pages.tap(slot: 0, in: tiles) == .back)
        #expect(pages.tap(slot: 1, in: tiles) == .shortcut(bundleID: "com.google.Chrome", index: 0, action: .keys(j)))
        #expect(pages.tap(slot: 2, in: tiles) == .shortcut(bundleID: "com.google.Chrome", index: 1, action: .keys(l)))
        #expect(pages.tap(slot: 3, in: tiles) == nil)
    }

    @Test func closeReturnsToTheMainPage() {
        var pages = ControlPages()
        let result1 = pages.close()
        #expect(!result1)
        pages.open(bundleID: "com.google.Chrome")
        let result2 = pages.close()
        #expect(result2)
        #expect(pages.openTile(in: tiles) == nil)
        #expect(pages.tap(slot: 0, in: tiles) == .tile(0))
    }

    @Test func openingAnAppWithoutAPageChangesNothing() {
        var pages = ControlPages()
        pages.open(bundleID: "com.apple.Safari")
        #expect(pages.openTile(in: tiles) == nil)
        #expect(pages.slotCount(in: tiles) == 3)
        #expect(pages.tap(slot: 0, in: tiles) == .tile(0))
    }

    @Test func pageFollowsItsAppWhenTilesAreReordered() {
        var pages = ControlPages()
        pages.open(bundleID: "com.google.Chrome")
        let reordered = [tiles[1], tiles[2], tiles[0]]
        let result3 = pages.sync(with: reordered)
        #expect(!result3)
        #expect(pages.openTile(in: reordered) == 0)
    }

    @Test func pageClosesWhenItsAppIsGone() {
        var pages = ControlPages()
        pages.open(bundleID: "com.google.Chrome")
        let result4 = pages.sync(with: [tiles[0], tiles[2]])
        #expect(result4)
        #expect(pages.openBundleID == nil)
    }

    @Test func pageClosesWhenItsKeyCombinationsAreGone() {
        var pages = ControlPages()
        pages.open(bundleID: "com.google.Chrome")
        let result5 = pages.sync(with: [tiles[0], app("com.google.Chrome"), tiles[2]])
        #expect(result5)
        #expect(pages.openBundleID == nil)
    }

    @Test func pageStaysWhenOnlyItsKeyCombinationsChange() {
        var pages = ControlPages()
        pages.open(bundleID: "com.google.Chrome")
        let changed = [tiles[0], app("com.google.Chrome", [l]), tiles[2]]
        let result6 = pages.sync(with: changed)
        #expect(!result6)
        #expect(pages.slotCount(in: changed) == 2)
        #expect(pages.tap(slot: 1, in: changed) == .shortcut(bundleID: "com.google.Chrome", index: 0, action: .keys(l)))
    }

    @Test func withTwoEntriesOfOneAppThePageBelongsToTheFirstWithKeyCombinations() {
        let doubled = [app("com.google.Chrome"), app("com.google.Chrome", [j])]
        var pages = ControlPages()
        #expect(pages.tap(slot: 0, in: doubled) == .tile(0))
        pages.open(bundleID: "com.google.Chrome")
        #expect(pages.openTile(in: doubled) == 1)
        #expect(pages.tap(slot: 1, in: doubled) == .shortcut(bundleID: "com.google.Chrome", index: 0, action: .keys(j)))
    }

    @Test func syncWithoutAnOpenPageDoesNothing() {
        var pages = ControlPages()
        let result7 = pages.sync(with: tiles)
        #expect(!result7)
    }

    @Test func menuCommandTileIsAPageTapToo() {
        let path = MenuPath(names: ["Tab", "Website stummschalten"])
        let page = [ControlTile(title: nil, symbol: nil, action: .app(bundleID: "com.google.Chrome"),
                                shortcuts: [ControlTile(title: nil, symbol: nil, action: .menu(path))])]
        var pages = ControlPages()
        pages.open(bundleID: "com.google.Chrome")
        #expect(pages.tap(slot: 1, in: page) == .shortcut(bundleID: "com.google.Chrome", index: 0, action: .menu(path)))
    }

    /// Zurück und gleich wieder öffnen: Was vorher auf der Seite unterwegs war, gilt nicht mehr.
    @Test func reopeningAPageIsNotTheSamePageAsBefore() {
        var pages = ControlPages()
        pages.open(bundleID: "com.google.Chrome")
        let before = pages
        pages.close()
        pages.open(bundleID: "com.google.Chrome")
        #expect(pages != before)
        #expect(pages.openTile(in: tiles) == 1)
    }

    @Test func invalidatingMakesAnOpenPageDifferFromItsEarlierSelf() {
        var pages = ControlPages()
        pages.open(bundleID: "com.google.Chrome")
        let before = pages
        pages.invalidatePending()
        #expect(pages != before)
        #expect(pages.openBundleID == "com.google.Chrome")
    }

    @Test func nothingChangesWithoutAnEvent() {
        var pages = ControlPages()
        pages.open(bundleID: "com.google.Chrome")
        let before = pages
        let closed = pages.sync(with: tiles)
        #expect(!closed)
        #expect(pages == before)
    }

    // MARK: Seiten-Kacheln

    @Test func slotsFollowWhatIsVisibleOnTheCurrentSite() {
        func key(_ k: String, _ site: String? = nil) -> ControlTile {
            ControlTile(title: nil, symbol: nil, action: .keys(KeyCombo(modifiers: [], key: k)), site: site)
        }
        let page = [ControlTile(title: nil, symbol: nil, action: .app(bundleID: "com.google.Chrome"),
                                shortcuts: [key("a"), key("j", "youtube.com"), key("b"), key("m", "google.com")])]
        var pages = ControlPages()
        pages.open(bundleID: "com.google.Chrome")
        func action(_ k: String) -> TileAction { .keys(KeyCombo(modifiers: [], key: k)) }

        #expect(pages.slotCount(in: page) == 3)
        #expect(pages.slotCount(in: page, site: nil) == 3)
        #expect(pages.tap(slot: 2, in: page) == .shortcut(bundleID: "com.google.Chrome", index: 2, action: action("b")))
        #expect(pages.tap(slot: 3, in: page) == nil)

        #expect(pages.slotCount(in: page, site: "youtube.com") == 4)
        #expect(pages.tap(slot: 0, in: page, site: "youtube.com") == .back)
        #expect(pages.tap(slot: 1, in: page, site: "youtube.com") == .shortcut(bundleID: "com.google.Chrome", index: 0, action: action("a")))
        #expect(pages.tap(slot: 2, in: page, site: "youtube.com") == .shortcut(bundleID: "com.google.Chrome", index: 2, action: action("b")))
        #expect(pages.tap(slot: 3, in: page, site: "youtube.com") == .shortcut(bundleID: "com.google.Chrome", index: 1, action: action("j")))
        #expect(pages.tap(slot: 4, in: page, site: "youtube.com") == nil)
        #expect(pages.tap(slot: 3, in: page, site: "google.com") == .shortcut(bundleID: "com.google.Chrome", index: 3, action: action("m")))
        #expect(pages.tap(slot: 3, in: page, site: "apple.com") == nil)
    }
}
