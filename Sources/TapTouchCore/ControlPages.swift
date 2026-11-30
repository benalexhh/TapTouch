/// Was ein Tipp auf einen Platz im Raster der Steuerung bedeutet.
public enum PageTap: Equatable, Sendable {
    /// Eine Kachel der normalen Seite, die einfach ihre Aktion ausführt.
    case tile(Int)
    /// Eine Programm-Kachel mit eigener Seite.
    case openPage(tile: Int, bundleID: String)
    case back
    /// Die Kachel `index` auf der Seite des Programms: ein Tastenkürzel oder ein Menübefehl.
    case shortcut(bundleID: String, index: Int, action: TileAction)
}

/// Welche Seite die Steuerung zeigt: die normalen Kacheln oder die Kürzel eines Programms.
///
/// Die offene Seite hängt am Programm, nicht am Platz seiner Kachel, damit sie ein Umsortieren
/// übersteht.
public struct ControlPages: Equatable, Sendable {
    public private(set) var openBundleID: String?
    /// Zählt bei jedem Öffnen, Schließen und Verwerfen hoch. So ist eine Seite, die geschlossen
    /// und gleich wieder geöffnet wurde, nicht dieselbe wie vorher: Was auf der alten unterwegs
    /// war (ein Menübefehl, eine Rückmeldung), gilt für die neue nicht.
    private var generation = 0

    public init() {}

    /// Was auf der offenen Seite noch unterwegs ist, soll nicht mehr gelten (Sperre, Zurück).
    public mutating func invalidatePending() {
        generation += 1
    }

    /// Die Kachel, deren Seite offen ist: die erste dieses Programms, die Kürzel hat.
    public func openTile(in tiles: [ControlTile]) -> Int? {
        guard let openBundleID else { return nil }
        return tiles.firstIndex { tile in
            guard tile.hasPage, case .app(let bundleID) = tile.action else { return false }
            return bundleID.lowercased() == openBundleID.lowercased()
        }
    }

    /// So viele Plätze zeigt das Raster gerade.
    /// `site`: die Webseite, die im Programm der Seite gerade offen ist.
    public func slotCount(in tiles: [ControlTile], site: String? = nil) -> Int {
        guard let open = openTile(in: tiles) else { return tiles.count }
        return 1 + PageView.visible(tiles[open].shortcuts, onSite: site).count
    }

    /// `nil` für einen Platz, auf dem nichts liegt.
    /// `index` in `.shortcut` ist die Stelle in der Liste der Datei, nicht der Platz im Raster.
    public func tap(slot: Int, in tiles: [ControlTile], site: String? = nil) -> PageTap? {
        if let open = openTile(in: tiles) {
            guard slot != 0 else { return .back }
            let shortcuts = tiles[open].shortcuts
            let visible = PageView.visible(shortcuts, onSite: site)
            guard visible.indices.contains(slot - 1), case .app(let bundleID) = tiles[open].action else { return nil }
            let index = visible[slot - 1]
            return .shortcut(bundleID: bundleID, index: index, action: shortcuts[index].action)
        }
        guard tiles.indices.contains(slot) else { return nil }
        if tiles[slot].hasPage, case .app(let bundleID) = tiles[slot].action {
            return .openPage(tile: slot, bundleID: bundleID)
        }
        return .tile(slot)
    }

    public mutating func open(bundleID: String) {
        generation += 1
        openBundleID = bundleID
    }

    /// `true`, wenn eine Seite offen war.
    @discardableResult
    public mutating func close() -> Bool {
        guard openBundleID != nil else { return false }
        generation += 1
        openBundleID = nil
        return true
    }

    /// Nach geänderter Belegung: schließt die Seite, wenn ihr Programm fehlt oder keine Kürzel
    /// mehr hat. `true`, wenn dabei eine Seite geschlossen wurde.
    @discardableResult
    public mutating func sync(with tiles: [ControlTile]) -> Bool {
        guard openBundleID != nil, openTile(in: tiles) == nil else { return false }
        generation += 1
        openBundleID = nil
        return true
    }
}
