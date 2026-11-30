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

    /// Das Kürzel in der Schreibweise der Einstellungsdatei, z. B. `ctrl+cmd+q`.
    public var fileText: String {
        let order: [(KeyModifier, String)] = [(.control, "ctrl"), (.option, "alt"), (.shift, "shift"), (.command, "cmd")]
        return (order.filter { modifiers.contains($0.0) }.map(\.1) + [key]).joined(separator: "+")
    }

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

/// Ein Befehl aus der Menüleiste eines Programms.
public struct MenuPath: Equatable, Sendable {
    /// Menü und Befehl, bei einem Untermenü Menü, Untermenü und Befehl; genau so, wie das
    /// Programm sie zeigt.
    public let names: [String]
    /// Weitere Namen, unter denen der Befehl im selben Menü stehen kann (er heißt je nach
    /// Zustand anders).
    public let alternates: [String]
    /// Das Tastenkürzel des Befehls: Ersatz, wenn er im Menü nicht mehr zu finden ist.
    public let fallback: KeyCombo?

    public init(names: [String], alternates: [String] = [], fallback: KeyCombo? = nil) {
        self.names = names
        self.alternates = alternates
        self.fallback = fallback
    }
}

public enum TileAction: Equatable, Sendable {
    case app(bundleID: String)
    case keys(KeyCombo)
    case shortcut(name: String)
    case address(String)
    /// Nur auf der Seite eines Programms.
    case menu(MenuPath)
}

public struct ControlTile: Equatable, Sendable {
    /// Der Titel aus der Datei; `nil`, wenn dort keiner steht. Dann benennt `TileNaming` die Kachel.
    public let title: String?

    /// Nur bei Programmen: die Tastenkürzel-Kacheln ihrer Seite. Jede hat ein Kürzel als Aktion.
    public let shortcuts: [ControlTile]

    /// Nur bei Kürzeln einer Programm-Seite: der Rechnername der Webseite, zu der das Kürzel
    /// gehört. Ihre Kachel zeigt das Symbol der Seite als Abzeichen.
    public let site: String?

    public init(title: String?, symbol: String?, action: TileAction, shortcuts: [ControlTile] = [],
                site: String? = nil) {
        self.title = title
        self.symbol = symbol
        self.action = action
        self.shortcuts = shortcuts
        self.site = site
    }

    /// Ein Programm mit eigenen Kürzeln: Tippen öffnet seine Seite.
    public var hasPage: Bool {
        if case .app = action { return !shortcuts.isEmpty }
        return false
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
            case .success(let tile):
                let page = shortcuts(of: entry, tile: tile, number: index + 1, texts: texts)
                problems += page.problems
                tiles.append(ControlTile(title: tile.title, symbol: tile.symbol, action: tile.action,
                                         shortcuts: page.shortcuts))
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

    /// Die Kürzel-Kacheln eines Eintrags (Feld „kacheln“) und was an ihnen nicht stimmt.
    private static func shortcuts(of entry: Any, tile parent: ControlTile, number: Int,
                                  texts: Texts) -> (shortcuts: [ControlTile], problems: [String]) {
        guard let fields = entry as? [String: Any], let raw = fields["kacheln"] else { return ([], []) }
        guard case .app = parent.action else {
            return ([], [texts.tileProblem(number: number, reason: texts.shortcutsOnlyForApps)])
        }
        guard let entries = raw as? [Any] else {
            return ([], [texts.tileProblem(number: number, reason: texts.shortcutsNotAList)])
        }
        var result: [ControlTile] = []
        var problems: [String] = []
        for (index, entry) in entries.enumerated() {
            switch tile(from: entry, texts: texts, onPage: true) {
            case .success(let shortcut):
                var site: String?
                if let raw = (entry as? [String: Any])?["seite"] {
                    let reason: String?
                    if let text = raw as? String {
                        site = SiteIcon.host(from: text)
                        reason = site == nil ? texts.siteUnreadable(text) : nil
                    } else {
                        reason = texts.siteNotText
                    }
                    if let reason {
                        // Ohne lesbare Webseite wäre die Kachel überall zu sehen: Sie entfällt.
                        problems.append(texts.shortcutProblem(tile: number, number: index + 1, reason: reason))
                        continue
                    }
                }
                result.append(ControlTile(title: shortcut.title, symbol: shortcut.symbol, action: shortcut.action,
                                          site: site))
            case .failure(let reason):
                problems.append(texts.shortcutProblem(tile: number, number: index + 1, reason: reason.text))
            }
        }
        // Nie mehr als 14 zugleich sichtbar: die allgemeinen, und je Webseite die allgemeinen samt ihren.
        let limited = PageView.limited(result)
        if limited.generalCut {
            problems.append(texts.tileProblem(number: number,
                                              reason: texts.tooManyShortcuts(limit: ControlLayout.maxPageShortcuts)))
        }
        for site in limited.overfullSites {
            problems.append(texts.tileProblem(
                number: number, reason: texts.tooManyShortcutsForSite(site, limit: ControlLayout.maxPageShortcuts)))
        }
        return (limited.kept, problems)
    }

    /// Ein Menübefehl: „wert“ ist die Liste der Namen, „auch“ und „tasten“ sind freiwillig.
    private static func menuTile(from fields: [String: Any], title: String?, symbol: String?,
                                 texts: Texts) -> Result<ControlTile, Reason> {
        func names(_ value: Any?) -> [String]? {
            guard let list = value as? [Any] else { return nil }
            let names = list.compactMap { $0 as? String }
            guard names.count == list.count,
                  names.allSatisfy({ !$0.trimmingCharacters(in: .whitespaces).isEmpty }) else { return nil }
            return names
        }
        guard let path = names(fields["wert"]), (2...3).contains(path.count) else {
            return .failure(Reason(text: texts.menuValueNotAList))
        }
        var alternates: [String] = []
        if let raw = fields["auch"] {
            guard let list = names(raw) else { return .failure(Reason(text: texts.alternatesNotAList)) }
            alternates = list
        }
        var fallback: KeyCombo?
        if let raw = fields["tasten"] {
            guard let text = raw as? String else { return .failure(Reason(text: texts.fallbackNotText)) }
            guard let combo = KeyCombo(parsing: text) else {
                return .failure(Reason(text: texts.tileKeyComboUnreadable(text)))
            }
            fallback = combo
        }
        return .success(ControlTile(title: title, symbol: symbol,
                                    action: .menu(MenuPath(names: path, alternates: alternates, fallback: fallback))))
    }

    /// `onPage`: ein Eintrag auf der Seite eines Programms. Dort gibt es Tastenkürzel und Menübefehle, und
    /// „aktion“ darf fehlen.
    private static func tile(from entry: Any, texts: Texts, onPage: Bool = false) -> Result<ControlTile, Reason> {
        guard let fields = entry as? [String: Any] else {
            return .failure(Reason(text: texts.tileIsNoObject))
        }
        func text(_ name: String) -> String? {
            guard let value = fields[name] as? String else { return nil }
            let trimmed = value.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? nil : trimmed
        }
        let kind: String
        if onPage {
            kind = text("aktion") ?? "tasten"
            if kind == "menü" || kind == "menu" {
                return menuTile(from: fields, title: text("titel"), symbol: text("symbol"), texts: texts)
            }
            guard kind == "tasten" else { return .failure(Reason(text: texts.pageActionNotAllowed(kind))) }
        } else {
            guard let given = text("aktion") else { return .failure(Reason(text: texts.tileActionMissing)) }
            kind = given
        }
        // Eine unbekannte Aktion zuerst melden: Ihr „wert“ kann jede Form haben.
        guard ["app", "kurzbefehl", "adresse", "tasten"].contains(kind) else {
            return .failure(Reason(text: texts.tileActionUnknown(kind)))
        }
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
