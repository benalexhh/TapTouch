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
    /// Der Titel aus der Datei; `nil`, wenn dort keiner steht. Dann benennt `TileNaming` die Kachel.
    public let title: String?

    public init(title: String?, symbol: String?, action: TileAction) {
        self.title = title
        self.symbol = symbol
        self.action = action
    }
    /// Name eines Symbols aus Apples Symbolsatz; optional.
    public let symbol: String?
    public let action: TileAction
}

/// Die Kacheln der Steuerung, gelesen aus der Einstellungsdatei.
public struct ControlConfig: Equatable, Sendable {
    /// Höchstens 15.
    public let tiles: [ControlTile]
    /// Was an einzelnen Kacheln nicht stimmt; in der Sprache der übergebenen Texte, für das Menü.
    public let problems: [String]

    /// Die Startbelegung als Datei-Text. Die App legt die Datei damit an, wenn sie fehlt.
    public static let defaultFileContents = """
    {
      "kacheln": [
        { "aktion": "app", "wert": "com.apple.finder" },
        { "aktion": "app", "wert": "com.apple.Safari" },
        { "aktion": "app", "wert": "com.apple.mail" },
        { "aktion": "app", "wert": "com.apple.iCal" },
        { "aktion": "app", "wert": "com.apple.systempreferences" },
        { "symbol": "rectangle.3.group", "aktion": "tasten", "wert": "ctrl+up" },
        { "symbol": "macwindow", "aktion": "tasten", "wert": "f11" },
        { "symbol": "camera.viewfinder", "aktion": "tasten", "wert": "cmd+shift+3" },
        { "symbol": "lock", "aktion": "tasten", "wert": "ctrl+cmd+q" },
        { "symbol": "magnifyingglass", "aktion": "tasten", "wert": "cmd+space" }
      ]
    }

    """

    /// Die Startbelegung.
    public static let `default`: ControlConfig = parse(Data(defaultFileContents.utf8), texts: Texts(language: .english)).config
        ?? ControlConfig(tiles: [], problems: [])

    /// `config` ist `nil`, wenn die Datei als Ganzes nicht lesbar ist; `problem` sagt dann, warum.
    public static func parse(_ data: Data, texts: Texts) -> (config: ControlConfig?, problem: String?) {
        let root: Any
        do {
            root = try JSONSerialization.jsonObject(with: data)
        } catch {
            return (nil, texts.fileIsNotJSON(error.localizedDescription))
        }
        guard let object = root as? [String: Any] else {
            return (nil, texts.fileTopLevelIsNoObject)
        }
        guard let entries = object["kacheln"] as? [Any] else {
            return (nil, texts.fileHasNoTileList)
        }

        var tiles: [ControlTile] = []
        var problems: [String] = []
        for (index, entry) in entries.enumerated() {
            switch tile(from: entry, texts: texts) {
            case .success(let tile): tiles.append(tile)
            case .failure(let reason): problems.append(texts.tileProblem(number: index + 1, reason: reason.text))
            }
        }
        if tiles.isEmpty, let first = problems.first {
            // Keine einzige Kachel stimmt: als Ganzes ablehnen, damit die Ansicht nicht leer wird.
            return (nil, texts.noTileIsValid(first))
        }
        if tiles.count > ControlLayout.maxTiles {
            tiles = Array(tiles.prefix(ControlLayout.maxTiles))
            problems.append(texts.tooManyTiles(limit: ControlLayout.maxTiles))
        }
        return (ControlConfig(tiles: tiles, problems: problems), nil)
    }

    private struct Reason: Error {
        let text: String
    }

    private static func tile(from entry: Any, texts: Texts) -> Result<ControlTile, Reason> {
        guard let fields = entry as? [String: Any] else {
            return .failure(Reason(text: texts.tileIsNoObject))
        }
        func text(_ name: String) -> String? {
            guard let value = fields[name] as? String else { return nil }
            let trimmed = value.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? nil : trimmed
        }
        guard let kind = text("aktion") else { return .failure(Reason(text: texts.tileActionMissing)) }
        guard let value = text("wert") else { return .failure(Reason(text: texts.tileValueMissing)) }

        let action: TileAction
        switch kind {
        case "app": action = .app(bundleID: value)
        case "kurzbefehl": action = .shortcut(name: value)
        case "adresse": action = .address(value)
        case "tasten":
            guard let combo = KeyCombo(parsing: value) else {
                return .failure(Reason(text: texts.tileKeyComboUnreadable(value)))
            }
            action = .keys(combo)
        default:
            return .failure(Reason(text: texts.tileActionUnknown(kind)))
        }
        return .success(ControlTile(title: text("titel"), symbol: text("symbol"), action: action))
    }
}
