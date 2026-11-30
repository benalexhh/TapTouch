/// Alle Texte, die TapTouch selbst zeigt, je einmal deutsch und englisch.
///
/// Jeder Text entsteht über `pick`, damit keine Fassung fehlen kann.
public struct Texts: Sendable {
    public let language: Language

    public init(language: Language) {
        self.language = language
    }

    func pick(_ german: String, _ english: String) -> String {
        switch language {
        case .german: german
        case .english: english
        }
    }
}

// MARK: Leiste und Statuszeile

extension Texts {
    public func title(for mode: SurfaceMode) -> String {
        switch mode {
        case .touchpad: pick("Touchpad", "Touchpad")
        case .keyboard: pick("Tastatur", "Keyboard")
        case .keys: pick("Steuerung", "Control")
        case .dashboards: pick("Kurzbefehle", "Shortcuts")
        case .screen: pick("Desktop", "Desktop")
        }
    }

    public func title(for status: AppStatus) -> String {
        switch status {
        case .inputMonitoringMissing:
            pick("Freigabe „Eingabeüberwachung“ fehlt", "\"Input Monitoring\" permission is missing")
        case .tapDisconnected: pick("Tap nicht angeschlossen", "Tap not connected")
        case .displayNotFound:
            pick("Tap-Bildschirm nicht gefunden – läuft DisplayLink Manager?",
                 "Tap display not found – is DisplayLink Manager running?")
        case .displayMirrored: pick("Tap-Bildschirm ist gespiegelt", "Tap display is mirrored")
        case .accessibilityMissing:
            pick("Freigabe „Bedienungshilfen“ fehlt", "\"Accessibility\" permission is missing")
        case .disabled: pick("Touch ausgeschaltet", "Touch off")
        case .active: pick("Touch aktiv", "Touch active")
        }
    }
}

// MARK: Probleme der Einstellungsdatei (Feldnamen werden unverändert zitiert)

extension Texts {
    func fileIsNotJSON(_ detail: String) -> String {
        pick("Die Datei ist kein gültiges JSON (\(detail)).", "The file is not valid JSON (\(detail)).")
    }
    var fileTopLevelIsNoObject: String {
        pick("Die oberste Ebene muss ein Objekt mit dem Eintrag „kacheln“ sein.",
             "The top level must be an object with the entry \"kacheln\".")
    }
    var fileHasNoTileList: String {
        pick("Der Eintrag „kacheln“ fehlt oder ist keine Liste.", "The entry \"kacheln\" is missing or not a list.")
    }
    func tileProblem(number: Int, reason: String) -> String {
        pick("Kachel \(number): \(reason)", "Tile \(number): \(reason)")
    }
    func noTileIsValid(_ firstProblem: String) -> String {
        pick("Keine Kachel ist gültig. \(firstProblem)", "No tile is valid. \(firstProblem)")
    }
    func tooManyTiles(limit: Int) -> String {
        pick("Mehr als \(limit) Kacheln: nur die ersten \(limit) werden gezeigt.",
             "More than \(limit) tiles: only the first \(limit) are shown.")
    }
    var tileIsNoObject: String { pick("Der Eintrag ist kein Objekt.", "The entry is not an object.") }
    var tileActionMissing: String { pick("„aktion“ fehlt oder ist leer.", "\"aktion\" is missing or empty.") }
    var tileValueMissing: String { pick("„wert“ fehlt oder ist kein Text.", "\"wert\" is missing or not text.") }
    func tileKeyComboUnreadable(_ value: String) -> String {
        pick("Tastenkürzel „\(value)“ ist nicht lesbar.", "Key combination \"\(value)\" cannot be read.")
    }
    func tileActionUnknown(_ kind: String) -> String {
        pick("Aktion „\(kind)“ ist unbekannt.", "Action \"\(kind)\" is unknown.")
    }
}

// MARK: Namen für Tastenkürzel

extension Texts {
    /// Der eingebaute Name eines bekannten Kürzels.
    public func name(for combo: KeyCombo) -> String? {
        switch (combo.modifiers, combo.key) {
        case ([.control], "up"): pick("Mission Control", "Mission Control")
        case ([], "f11"): pick("Schreibtisch zeigen", "Show Desktop")
        case ([.command, .shift], "3"): pick("Bildschirmfoto", "Screenshot")
        case ([.command, .shift], "4"): pick("Bildschirmfoto (Ausschnitt)", "Screenshot (Selection)")
        case ([.command, .shift], "5"): pick("Bildschirmfoto-Werkzeug", "Screenshot Tool")
        case ([.control, .command], "q"): pick("Bildschirm sperren", "Lock Screen")
        case ([.command], "space"): pick("Spotlight", "Spotlight")
        default: nil
        }
    }

    /// Das Kürzel in Mac-Schreibweise, z. B. `⌃⌘Q`.
    public func notation(for combo: KeyCombo) -> String {
        let order: [(KeyModifier, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        let modifiers = order.filter { combo.modifiers.contains($0.0) }.map(\.1).joined()
        let key: String = switch combo.key {
        case "space": pick("Leertaste", "Space")
        case "return": "↩"
        case "tab": "⇥"
        case "delete": "⌫"
        case "esc": "esc"
        case "up": "↑"
        case "down": "↓"
        case "left": "←"
        case "right": "→"
        default: combo.key.uppercased()
        }
        return modifiers + key
    }
}
