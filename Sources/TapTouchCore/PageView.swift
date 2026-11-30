/// Was auf der Seite eines Programms zu sehen ist: Kacheln ohne Webseite immer, Kacheln einer
/// Webseite nur, solange der aktive Tab des Programms zu ihr gehört.
public enum PageView {
    /// Die Webseite `host` gehört zu `site`, wenn sie dieser Rechner ist oder ein Unterrechner
    /// davon. Beide klein geschrieben und ohne vorangestelltes `www.`.
    public static func matches(host: String, site: String) -> Bool {
        guard !host.isEmpty, !site.isEmpty else { return false }
        return host == site || host.hasSuffix("." + site)
    }

    /// Die Stellen der sichtbaren Kacheln in `shortcuts`, in der Reihenfolge, in der sie
    /// gezeigt werden: erst alle ohne Webseite, dann die der aktuellen Webseite. So behalten
    /// die allgemeinen Kacheln ihren Platz, egal welche Webseite offen ist.
    public static func visible(_ shortcuts: [ControlTile], onSite host: String?) -> [Int] {
        let general = shortcuts.indices.filter { shortcuts[$0].site == nil }
        guard let host else { return general }
        return general + shortcuts.indices.filter { index in
            shortcuts[index].site.map { matches(host: host, site: $0) } ?? false
        }
    }

    public static func hasSiteTiles(_ shortcuts: [ControlTile]) -> Bool {
        shortcuts.contains { $0.site != nil }
    }

    /// Kürzt eine Seite so, dass nie mehr als `ControlLayout.maxPageShortcuts` Kacheln zugleich
    /// zu sehen sind: die allgemeinen für sich, und für jede genannte Webseite die allgemeinen
    /// samt allem, was auf ihr zu sehen ist. Gestrichen wird vom Ende.
    /// `generalCut`: Es gab zu viele Kacheln ohne Webseite. `overfullSites`: Webseiten, für die
    /// Kacheln gestrichen wurden.
    static func limited(_ shortcuts: [ControlTile]) -> (kept: [ControlTile], generalCut: Bool, overfullSites: [String]) {
        let limit = ControlLayout.maxPageShortcuts
        var kept = shortcuts
        var generalCut = false
        var generalCount = 0
        kept.removeAll { tile in
            guard tile.site == nil else { return false }
            generalCount += 1
            if generalCount > limit { generalCut = true }
            return generalCount > limit
        }
        var sites: [String] = []
        for site in shortcuts.compactMap(\.site) where !sites.contains(site) { sites.append(site) }
        var overfull: [String] = []
        for site in sites {
            while visible(kept, onSite: site).count > limit {
                // Zuerst die eigenen Kacheln dieser Webseite, erst dann die einer übergeordneten.
                guard let last = kept.lastIndex(where: { $0.site == site })
                    ?? kept.lastIndex(where: { $0.site.map { matches(host: site, site: $0) } ?? false }) else { break }
                kept.remove(at: last)
                if !overfull.contains(site) { overfull.append(site) }
            }
        }
        return (kept, generalCut, overfull)
    }

    /// Passt noch eine Kachel dieser Webseite (`nil`: ohne Webseite) auf die Seite?
    public static func canAdd(site: String?, to shortcuts: [ControlTile]) -> Bool {
        let added = shortcuts + [ControlTile(title: nil, symbol: nil, action: .keys(KeyCombo(modifiers: [], key: "a")),
                                             site: site)]
        let result = limited(added)
        return result.kept.count == added.count
    }
}
