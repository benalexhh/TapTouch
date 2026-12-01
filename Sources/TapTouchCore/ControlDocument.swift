import Foundation

/// Was aus einer Änderung an der Einstellungsdatei wurde.
public enum DocumentChange: Equatable, Sendable {
    case saved
    /// Es gab nichts zu ändern.
    case unchanged
    /// Kein Platz: die Steuerung oder die Seite (für diese Webseite) ist voll.
    case full
    /// Dasselbe Tastenkürzel liegt dort schon.
    case duplicate
    /// An der Stelle liegt nicht (mehr), was geändert werden sollte.
    case missing
}

/// Die Einstellungsdatei der Steuerung zum Bearbeiten.
///
/// Hält jeden Eintrag so, wie er in der Datei steht (alle Felder, auch unbekannte, und die
/// Schreibweise der Werte), damit Schreiben nichts verliert, was von Hand eingetragen wurde.
/// Verloren gehen nur Einrückung und Zeilenumbrüche.
public struct ControlDocument {
    /// Die rohen Einträge von „kacheln“, gleich lang und gleich geordnet wie `tiles`.
    private var entries: [[String: Any]]
    /// Was sonst noch auf der obersten Ebene steht.
    private let otherFields: [String: Any]
    public private(set) var tiles: [ControlTile]

    private static let listKey = "kacheln"
    /// Diese Felder stehen vorn, in dieser Reihenfolge; alle übrigen folgen alphabetisch.
    private static let fieldOrder = ["titel", "symbol", "aktion", "wert", "tasten", "auch", "seite"]

    /// `nil`, wenn die Datei als Ganzes nicht lesbar ist oder einzelne Kacheln Probleme haben:
    /// Was die App nicht versteht, darf sie nicht überschreiben.
    public init?(data: Data) {
        guard let config = ControlConfig.parse(data, texts: Texts(language: .english)).config, config.problems.isEmpty,
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entries = root[Self.listKey] as? [[String: Any]], entries.count == config.tiles.count else {
            return nil
        }
        self.entries = entries
        self.tiles = config.tiles
        var others = root
        others[Self.listKey] = nil
        self.otherFields = others
    }

    public func containsApp(bundleID: String) -> Bool {
        tiles.contains { tile in
            if case .app(let existing) = tile.action { return existing.lowercased() == bundleID.lowercased() }
            return false
        }
    }

    /// Die neue Kachel bekommt keinen Titel: Sie heißt wie das Programm.
    /// `false`, wenn das Programm schon eine Kachel hat oder das Raster voll ist.
    @discardableResult
    public mutating func addApp(bundleID: String) -> Bool {
        guard !containsApp(bundleID: bundleID), tiles.count < ControlLayout.maxTiles else { return false }
        entries.append(["aktion": "app", "wert": bundleID])
        tiles.append(ControlTile(title: nil, symbol: nil, action: .app(bundleID: bundleID)))
        return true
    }

    public mutating func remove(at index: Int) {
        guard tiles.indices.contains(index) else { return }
        entries.remove(at: index)
        tiles.remove(at: index)
    }

    /// `to` ist die Stelle nach dem Verschieben.
    public mutating func move(from: Int, to: Int) {
        guard tiles.indices.contains(from), tiles.indices.contains(to) else { return }
        entries.insert(entries.remove(at: from), at: to)
        tiles.insert(tiles.remove(at: from), at: to)
    }

    // MARK: Seite eines Programms

    /// Liegt an dieser Stelle noch genau diese Kachel? Ein offenes Blatt fragt das, bevor es
    /// ändert: Die Datei kann sich geändert haben, seit es geöffnet wurde.
    public func holds(_ expected: ControlTile, atTile tile: Int) -> Bool {
        tiles.indices.contains(tile) && tiles[tile] == expected
    }

    /// Dasselbe für eine Kachel auf der Seite eines Programms.
    public func holds(_ expected: ControlTile, at index: Int, ofTile tile: Int) -> Bool {
        tiles.indices.contains(tile) && tiles[tile].shortcuts.indices.contains(index)
            && tiles[tile].shortcuts[index] == expected
    }

    /// Ändert die Kürzel-Liste der Programm-Kachel `tile`. `change` liefert `false`, wenn es
    /// nichts zu ändern gab. Ergibt die Änderung keine gültige Datei, bleibt alles, wie es war.
    private mutating func editPage(ofTile tile: Int, _ change: (inout [[String: Any]]) -> Bool) -> Bool {
        guard tiles.indices.contains(tile), case .app = tiles[tile].action else { return false }
        let before = entries
        var list = entries[tile][Self.listKey] as? [[String: Any]] ?? []
        guard change(&list) else { return false }
        entries[tile][Self.listKey] = list.isEmpty ? nil : list
        guard let config = ControlConfig.parse(fileData(), texts: Texts(language: .english)).config,
              config.problems.isEmpty, config.tiles.count == entries.count else {
            entries = before
            return false
        }
        tiles = config.tiles
        return true
    }

    /// Legt einen Menübefehl als Kachel auf die Seite des Programms. `false`, wenn die Kachel
    /// kein Programm ist, die Seite voll ist oder der Befehl dort schon liegt.
    @discardableResult
    /// `site`: der Rechnername der Webseite, auf der die Kachel zu sehen sein soll; `nil` für immer.
    public mutating func addMenuCommand(_ path: MenuPath, title: String?, symbol: String?, site: String? = nil,
                                        toTile tile: Int) -> Bool {
        guard tiles.indices.contains(tile) else { return false }
        let existing = tiles[tile].shortcuts
        guard PageView.canAdd(site: site, to: existing) else { return false }
        let isThere = existing.contains { shortcut in
            if case .menu(let other) = shortcut.action { return MenuCommand.isSame(other, path) }
            return false
        }
        guard !isThere else { return false }
        var entry: [String: Any] = ["aktion": "menü", "wert": path.names]
        if let title = Self.cleaned(title) { entry["titel"] = title }
        if let symbol = Self.cleaned(symbol) { entry["symbol"] = symbol }
        if let fallback = path.fallback { entry["tasten"] = fallback.fileText }
        if !path.alternates.isEmpty { entry["auch"] = path.alternates }
        if let site = Self.cleaned(site) { entry["seite"] = site }
        return editPage(ofTile: tile) { list in
            list.append(entry)
            return true
        }
    }

    /// Entfernt eine Kachel von der Seite. Mit der letzten verschwindet die Seite.
    @discardableResult
    public mutating func removeShortcut(at index: Int, ofTile tile: Int) -> Bool {
        editPage(ofTile: tile) { list in
            guard list.indices.contains(index) else { return false }
            list.remove(at: index)
            return true
        }
    }

    /// `to` ist die Stelle nach dem Verschieben.
    @discardableResult
    public mutating func moveShortcut(from: Int, to: Int, ofTile tile: Int) -> Bool {
        editPage(ofTile: tile) { list in
            guard list.indices.contains(from), list.indices.contains(to), from != to else { return false }
            list.insert(list.remove(at: from), at: to)
            return true
        }
    }

    /// Setzt Titel und Symbol einer Kachel der Seite; `nil` oder leer entfernt das Feld.
    @discardableResult
    public mutating func updateShortcut(at index: Int, ofTile tile: Int, title: String?, symbol: String?) -> Bool {
        editPage(ofTile: tile) { list in
            guard list.indices.contains(index) else { return false }
            let before = list[index] as NSDictionary
            list[index]["titel"] = Self.cleaned(title)
            list[index]["symbol"] = Self.cleaned(symbol)
            return !before.isEqual(to: list[index])
        }
    }

    /// Setzt die weiteren Namen eines Menübefehls. Leere, doppelte und der eigene Name fallen weg.
    @discardableResult
    public mutating func setAlternates(_ names: [String], at index: Int, ofTile tile: Int) -> Bool {
        guard tiles.indices.contains(tile), tiles[tile].shortcuts.indices.contains(index),
              case .menu(let path) = tiles[tile].shortcuts[index].action else { return false }
        var kept: [String] = []
        for name in names where !name.trimmingCharacters(in: .whitespaces).isEmpty
            && name != path.names.last && !kept.contains(name) {
            kept.append(name)
        }
        guard kept != path.alternates else { return false }
        return editPage(ofTile: tile) { list in
            guard list.indices.contains(index) else { return false }
            list[index]["auch"] = kept.isEmpty ? nil : kept
            return true
        }
    }

    /// Setzt die Webseite einer Kachel der Seite; `nil` entfernt sie. `false`, wenn sich nichts
    /// ändert oder die Seite dadurch überfüllt würde.
    @discardableResult
    public mutating func setSite(_ site: String?, at index: Int, ofTile tile: Int) -> Bool {
        guard tiles.indices.contains(tile), tiles[tile].shortcuts.indices.contains(index),
              tiles[tile].shortcuts[index].site != Self.cleaned(site) else { return false }
        return editPage(ofTile: tile) { list in
            guard list.indices.contains(index) else { return false }
            list[index]["seite"] = Self.cleaned(site)
            return true
        }
    }

    // MARK: Tastenkürzel

    /// Ändert die Liste der Hauptseite. Ergibt die Änderung keine gültige Datei, bleibt alles,
    /// wie es war.
    private mutating func editMain(_ change: (inout [[String: Any]]) -> Void) -> Bool {
        let before = entries
        change(&entries)
        guard let config = ControlConfig.parse(fileData(), texts: Texts(language: .english)).config,
              config.problems.isEmpty, config.tiles.count == entries.count else {
            entries = before
            return false
        }
        tiles = config.tiles
        return true
    }

    private static func keyEntry(_ combo: KeyCombo, title: String?, symbol: String?, site: String?) -> [String: Any] {
        var entry: [String: Any] = ["aktion": "tasten", "wert": combo.fileText]
        if let title = cleaned(title) { entry["titel"] = title }
        if let symbol = cleaned(symbol) { entry["symbol"] = symbol }
        if let site = cleaned(site) { entry["seite"] = site }
        return entry
    }

    /// Legt eine Tastenkürzel-Kachel ans Ende der Hauptseite.
    public mutating func addKeys(_ combo: KeyCombo, title: String?, symbol: String?) -> DocumentChange {
        guard tiles.count < ControlLayout.maxTiles else { return .full }
        guard !tiles.contains(where: { $0.action == .keys(combo) }) else { return .duplicate }
        let entry = Self.keyEntry(combo, title: title, symbol: symbol, site: nil)
        return editMain { $0.append(entry) } ? .saved : .missing
    }

    /// Legt eine Tastenkürzel-Kachel auf die Seite des Programms `tile`. Doppelt ist dasselbe
    /// Kürzel für dieselbe Webseite.
    public mutating func addKeys(_ combo: KeyCombo, title: String?, symbol: String?, site: String?,
                                 toTile tile: Int) -> DocumentChange {
        guard tiles.indices.contains(tile), case .app = tiles[tile].action else { return .missing }
        let site = Self.cleaned(site)
        let existing = tiles[tile].shortcuts
        guard !existing.contains(where: { $0.action == .keys(combo) && $0.site == site }) else { return .duplicate }
        guard PageView.canAdd(site: site, to: existing) else { return .full }
        let entry = Self.keyEntry(combo, title: title, symbol: symbol, site: site)
        let added = editPage(ofTile: tile) { list in
            list.append(entry)
            return true
        }
        return added ? .saved : .missing
    }

    /// Ändert Name, Symbol und Kürzel einer Tastenkürzel-Kachel der Hauptseite; ganz oder gar nicht.
    /// Der Wert in der Datei wird nur neu geschrieben, wenn sich das Kürzel ändert.
    public mutating func editKeyTile(at index: Int, title: String?, symbol: String?, keys: KeyCombo) -> DocumentChange {
        guard tiles.indices.contains(index), case .keys(let old) = tiles[index].action else { return .missing }
        if keys != old {
            let taken = tiles.enumerated().contains { $0.offset != index && $0.element.action == .keys(keys) }
            guard !taken else { return .duplicate }
        }
        var copy = self
        let written = copy.editMain { list in
            list[index]["titel"] = Self.cleaned(title)
            list[index]["symbol"] = Self.cleaned(symbol)
            if keys != old { list[index]["wert"] = keys.fileText }
        }
        guard written else { return .missing }
        // Gleich gelesen heißt unverändert: Eine von Hand anders geschriebene Zeile bleibt, wie sie ist.
        guard copy.tiles != tiles else { return .unchanged }
        self = copy
        return .saved
    }

    /// Ändert eine Kachel auf der Seite eines Programms; ganz oder gar nicht: Wird ein Teil
    /// abgelehnt, bleibt die Datei, wie sie war.
    /// `keys`: das neue Kürzel einer Tastenkürzel-Kachel; `nil` lässt es. `alternates`: die
    /// weiteren Namen eines Menübefehls; `nil` lässt sie. `site`: `nil` für keine Webseite.
    public mutating func editShortcut(at index: Int, ofTile tile: Int, title: String?, symbol: String?,
                                      keys: KeyCombo?, alternates: [String]?, site: String?) -> DocumentChange {
        guard tiles.indices.contains(tile), tiles[tile].shortcuts.indices.contains(index) else { return .missing }
        let shortcuts = tiles[tile].shortcuts
        let current = shortcuts[index]
        let site = Self.cleaned(site)
        var newKeys: KeyCombo?
        if case .keys(let old) = current.action {
            let wanted = keys ?? old
            if wanted != old { newKeys = wanted }
            if wanted != old || site != current.site {
                let taken = shortcuts.enumerated().contains {
                    $0.offset != index && $0.element.action == .keys(wanted) && $0.element.site == site
                }
                guard !taken else { return .duplicate }
            }
        } else if keys != nil {
            return .missing
        }
        var copy = self
        copy.updateShortcut(at: index, ofTile: tile, title: title, symbol: symbol)
        if let newKeys {
            let written = copy.editPage(ofTile: tile) { list in
                list[index]["wert"] = newKeys.fileText
                return true
            }
            guard written else { return .missing }
        }
        if let alternates { copy.setAlternates(alternates, at: index, ofTile: tile) }
        if site != current.site, !copy.setSite(site, at: index, ofTile: tile) { return .full }
        // Gleich gelesen heißt unverändert: Eine von Hand anders geschriebene Zeile bleibt, wie sie ist.
        guard copy.tiles != tiles else { return .unchanged }
        self = copy
        return .saved
    }

    private static func cleaned(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespaces), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    /// Der Datei-Text: eine Kachel je Zeile.
    public func fileData() -> Data {
        var lines = ["{"]
        for key in otherFields.keys.sorted() {
            lines.append("  \(Self.json(key)): \(Self.json(otherFields[key] as Any)),")
        }
        if entries.isEmpty {
            lines.append("  \(Self.json(Self.listKey)): []")
        } else {
            lines.append("  \(Self.json(Self.listKey)): [")
            for (index, entry) in entries.enumerated() {
                lines.append("    \(Self.line(for: entry, indent: "    "))\(index < entries.count - 1 ? "," : "")")
            }
            lines.append("  ]")
        }
        lines.append("}")
        return Data((lines.joined(separator: "\n") + "\n").utf8)
    }

    /// Ein Eintrag als Zeile. Die Kürzel-Liste eines Programms bekommt je Kürzel eine eigene Zeile.
    private static func line(for entry: [String: Any], indent: String) -> String {
        let keys = fieldOrder.filter { entry[$0] != nil } + entry.keys.filter { !fieldOrder.contains($0) }.sorted()
        let fields = keys.map { key -> String in
            if key == listKey, let nested = entry[key] as? [[String: Any]], !nested.isEmpty {
                let inner = nested.map { "\(indent)    \(line(for: $0, indent: indent + "    "))" }
                return "\(json(key)): [\n\(inner.joined(separator: ",\n"))\n\(indent)]"
            }
            return "\(json(key)): \(json(entry[key] as Any))"
        }
        return "{ \(fields.joined(separator: ", ")) }"
    }

    /// Ein einzelner Wert als JSON-Text.
    private static func json(_ value: Any) -> String {
        // Listen einfacher Werte (die Namen eines Menübefehls) mit Abstand, gut lesbar.
        if let list = value as? [Any], !list.isEmpty, !list.contains(where: { $0 is [Any] || $0 is [String: Any] }) {
            return "[" + list.map(json).joined(separator: ", ") + "]"
        }
        let options: JSONSerialization.WritingOptions = [.fragmentsAllowed, .withoutEscapingSlashes, .sortedKeys]
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: options) else { return "null" }
        return String(decoding: data, as: UTF8.self)
    }
}
