/// Was ein Tipp auf einen Platz im Raster der Steuerung bedeutet.
public enum PageTap: Equatable, Sendable {
    /// Eine Kachel der normalen Seite, die einfach ihre Aktion ausführt.
    case tile(Int)
    /// Eine Programm-Kachel mit eigener Seite.
    case openPage(tile: Int, bundleID: String)
    case back
    /// Das Kürzel `index` auf der Seite des Programms.
    case shortcut(bundleID: String, index: Int, combo: KeyCombo)
}

/// Welche Seite die Steuerung zeigt: die normalen Kacheln oder die Kürzel eines Programms.
///
/// Die offene Seite hängt am Programm, nicht am Platz seiner Kachel, damit sie ein Umsortieren
/// übersteht.
public struct ControlPages: Equatable, Sendable {
    public private(set) var openBundleID: String?

    public init() {}

    /// Die Kachel, deren Seite offen ist: die erste dieses Programms, die Kürzel hat.
    public func openTile(in tiles: [ControlTile]) -> Int? {
        guard let openBundleID else { return nil }
        return tiles.firstIndex { tile in
            guard tile.hasPage, case .app(let bundleID) = tile.action else { return false }
            return bundleID.lowercased() == openBundleID.lowercased()
        }
    }

    /// So viele Plätze zeigt das Raster gerade.
    public func slotCount(in tiles: [ControlTile]) -> Int {
        guard let open = openTile(in: tiles) else { return tiles.count }
        return 1 + tiles[open].shortcuts.count
    }

    /// `nil` für einen Platz, auf dem nichts liegt.
    public func tap(slot: Int, in tiles: [ControlTile]) -> PageTap? {
        if let open = openTile(in: tiles) {
            guard slot != 0 else { return .back }
            let shortcuts = tiles[open].shortcuts
            guard shortcuts.indices.contains(slot - 1), case .app(let bundleID) = tiles[open].action,
                  case .keys(let combo) = shortcuts[slot - 1].action else { return nil }
            return .shortcut(bundleID: bundleID, index: slot - 1, combo: combo)
        }
        guard tiles.indices.contains(slot) else { return nil }
        if tiles[slot].hasPage, case .app(let bundleID) = tiles[slot].action {
            return .openPage(tile: slot, bundleID: bundleID)
        }
        return .tile(slot)
    }

    public mutating func open(bundleID: String) {
        openBundleID = bundleID
    }

    /// `true`, wenn eine Seite offen war.
    @discardableResult
    public mutating func close() -> Bool {
        defer { openBundleID = nil }
        return openBundleID != nil
    }

    /// Nach geänderter Belegung: schließt die Seite, wenn ihr Programm fehlt oder keine Kürzel
    /// mehr hat. `true`, wenn dabei eine Seite geschlossen wurde.
    @discardableResult
    public mutating func sync(with tiles: [ControlTile]) -> Bool {
        guard openBundleID != nil, openTile(in: tiles) == nil else { return false }
        openBundleID = nil
        return true
    }
}
