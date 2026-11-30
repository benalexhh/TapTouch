import Testing
@testable import TapTouchCore

@Suite struct SymbolCatalogTests {
    @Test func catalogIsLargeAndClean() {
        let all = SymbolCatalog.all
        #expect(all.count >= 250)
        #expect(Set(all).count == all.count)
        #expect(all.allSatisfy { name in !name.isEmpty && name.allSatisfy { "abcdefghijklmnopqrstuvwxyz0123456789.".contains($0) } })
        for name in ["plus.square", "speaker.slash", "gobackward.10", "arrow.left", "trash", "magnifyingglass"] {
            #expect(all.contains(name), "\(name)")
        }
        #expect(all.contains(SymbolCatalog.menuDefault))
    }

    @Test func emptySearchShowsEverything() {
        #expect(SymbolCatalog.search("") == SymbolCatalog.all)
        #expect(SymbolCatalog.search("   ") == SymbolCatalog.all)
    }

    @Test func searchFiltersByNameInCatalogOrder() {
        let found = SymbolCatalog.search("speaker")
        #expect(!found.isEmpty)
        #expect(found == SymbolCatalog.all.filter { $0.contains("speaker") })
        #expect(SymbolCatalog.search("  SPEAKER ") == found)
    }

    @Test func everyWordMustOccur() {
        let found = SymbolCatalog.search("arrow left")
        #expect(found.contains("arrow.left"))
        #expect(found.allSatisfy { $0.contains("arrow") && $0.contains("left") })
        #expect(found.count < SymbolCatalog.search("arrow").count)
    }

    @Test func noHit() {
        #expect(SymbolCatalog.search("gibtesnicht") == [])
    }
}
