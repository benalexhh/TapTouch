import Foundation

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
    private static let fieldOrder = ["titel", "symbol", "aktion", "wert", "seite"]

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
        let options: JSONSerialization.WritingOptions = [.fragmentsAllowed, .withoutEscapingSlashes, .sortedKeys]
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: options) else { return "null" }
        return String(decoding: data, as: UTF8.self)
    }
}
