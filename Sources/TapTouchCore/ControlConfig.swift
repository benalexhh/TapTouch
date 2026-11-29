import Foundation

/// Ein Tastenkürzel aus der Einstellungsdatei, z. B. `cmd+shift+5`.
public struct KeyCombo: Equatable, Sendable {
    public let modifiers: Set<KeyModifier>
    /// Klein geschrieben: ein einzelnes Zeichen oder ein Name wie `space`, `up`, `f11`.
    public let key: String

    public init(modifiers: Set<KeyModifier>, key: String) {
        self.modifiers = modifiers
        self.key = key
    }

    private static let modifierNames: [String: KeyModifier] = [
        "cmd": .command, "command": .command, "⌘": .command,
        "shift": .shift, "⇧": .shift,
        "alt": .option, "opt": .option, "option": .option, "⌥": .option,
        "ctrl": .control, "control": .control, "⌃": .control,
    ]
    private static let keyAliases = ["leertaste": "space", "enter": "return"]
    private static let namedKeys: Set<String> = Set(
        ["space", "return", "tab", "esc", "delete", "up", "down", "left", "right"] + (1...12).map { "f\($0)" })

    /// Teile mit `+` getrennt; Leerzeichen und Groß/Kleinschreibung sind egal. `nil`, wenn nicht lesbar.
    public init?(parsing text: String) {
        let parts = text.split(separator: "+", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        var modifiers: Set<KeyModifier> = []
        var key: String?
        for part in parts {
            if let modifier = Self.modifierNames[part] {
                modifiers.insert(modifier)
            } else {
                guard key == nil else { return nil }
                let name = Self.keyAliases[part] ?? part
                guard name.count == 1 || Self.namedKeys.contains(name) else { return nil }
                key = name
            }
        }
        guard let key else { return nil }
        self.init(modifiers: modifiers, key: key)
    }
}

public enum TileAction: Equatable, Sendable {
    case app(bundleID: String)
    case keys(KeyCombo)
    case shortcut(name: String)
    case address(String)
}

public struct ControlTile: Equatable, Sendable {
    public let title: String
    /// Name eines Symbols aus Apples Symbolsatz; optional.
    public let symbol: String?
    public let action: TileAction
}

/// Die Kacheln der Steuerung, gelesen aus der Einstellungsdatei.
public struct ControlConfig: Equatable, Sendable {
    /// Höchstens 15.
    public let tiles: [ControlTile]
    /// Was an einzelnen Kacheln nicht stimmt; deutsch, für das Menü.
    public let problems: [String]

    /// Die Startbelegung als Datei-Text. Die App legt die Datei damit an, wenn sie fehlt.
    public static let defaultFileContents = """
    {
      "kacheln": [
        { "titel": "Finder", "aktion": "app", "wert": "com.apple.finder" },
        { "titel": "Safari", "aktion": "app", "wert": "com.apple.Safari" },
        { "titel": "Mail", "aktion": "app", "wert": "com.apple.mail" },
        { "titel": "Kalender", "aktion": "app", "wert": "com.apple.iCal" },
        { "titel": "Systemeinstellungen", "aktion": "app", "wert": "com.apple.systempreferences" },
        { "titel": "Mission Control", "symbol": "rectangle.3.group", "aktion": "tasten", "wert": "ctrl+up" },
        { "titel": "Schreibtisch zeigen", "symbol": "macwindow", "aktion": "tasten", "wert": "f11" },
        { "titel": "Bildschirmfoto", "symbol": "camera.viewfinder", "aktion": "tasten", "wert": "cmd+shift+3" },
        { "titel": "Bildschirm sperren", "symbol": "lock", "aktion": "tasten", "wert": "ctrl+cmd+q" },
        { "titel": "Spotlight", "symbol": "magnifyingglass", "aktion": "tasten", "wert": "cmd+space" }
      ]
    }

    """

    /// Die Startbelegung.
    public static let `default`: ControlConfig = parse(Data(defaultFileContents.utf8)).config
        ?? ControlConfig(tiles: [], problems: [])

    /// `config` ist `nil`, wenn die Datei als Ganzes nicht lesbar ist; `problem` sagt dann, warum.
    public static func parse(_ data: Data) -> (config: ControlConfig?, problem: String?) {
        let root: Any
        do {
            root = try JSONSerialization.jsonObject(with: data)
        } catch {
            return (nil, "Die Datei ist kein gültiges JSON (\(error.localizedDescription)).")
        }
        guard let object = root as? [String: Any] else {
            return (nil, "Die oberste Ebene muss ein Objekt mit dem Eintrag „kacheln“ sein.")
        }
        guard let entries = object["kacheln"] as? [Any] else {
            return (nil, "Der Eintrag „kacheln“ fehlt oder ist keine Liste.")
        }

        var tiles: [ControlTile] = []
        var problems: [String] = []
        for (index, entry) in entries.enumerated() {
            switch tile(from: entry) {
            case .success(let tile): tiles.append(tile)
            case .failure(let reason): problems.append("Kachel \(index + 1): \(reason.text)")
            }
        }
        if tiles.isEmpty, let first = problems.first {
            // Keine einzige Kachel stimmt: als Ganzes ablehnen, damit die Ansicht nicht leer wird.
            return (nil, "Keine Kachel ist gültig. \(first)")
        }
        if tiles.count > ControlLayout.maxTiles {
            tiles = Array(tiles.prefix(ControlLayout.maxTiles))
            problems.append("Mehr als \(ControlLayout.maxTiles) Kacheln: nur die ersten \(ControlLayout.maxTiles) werden gezeigt.")
        }
        return (ControlConfig(tiles: tiles, problems: problems), nil)
    }

    private struct Reason: Error {
        let text: String
    }

    private static func tile(from entry: Any) -> Result<ControlTile, Reason> {
        guard let fields = entry as? [String: Any] else {
            return .failure(Reason(text: "Der Eintrag ist kein Objekt."))
        }
        func text(_ name: String) -> String? {
            guard let value = fields[name] as? String else { return nil }
            let trimmed = value.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? nil : trimmed
        }
        guard let title = text("titel") else { return .failure(Reason(text: "„titel“ fehlt oder ist leer.")) }
        guard let kind = text("aktion") else { return .failure(Reason(text: "„aktion“ fehlt oder ist leer.")) }
        guard let value = text("wert") else { return .failure(Reason(text: "„wert“ fehlt oder ist kein Text.")) }

        let action: TileAction
        switch kind {
        case "app": action = .app(bundleID: value)
        case "kurzbefehl": action = .shortcut(name: value)
        case "adresse": action = .address(value)
        case "tasten":
            guard let combo = KeyCombo(parsing: value) else {
                return .failure(Reason(text: "Tastenkürzel „\(value)“ ist nicht lesbar."))
            }
            action = .keys(combo)
        default:
            return .failure(Reason(text: "Aktion „\(kind)“ ist unbekannt."))
        }
        return .success(ControlTile(title: title, symbol: text("symbol"), action: action))
    }
}
