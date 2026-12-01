import Foundation

/// Die Regeln, nach denen im Einstellungsfenster ein Tastenkürzel eingegeben wird.
public enum KeyEntry {
    private static let namedKeys: [Int: String] = {
        var keys = [36: "return", 48: "tab", 49: "space", 51: "delete", 53: "esc",
                    123: "left", 124: "right", 125: "down", 126: "up"]
        for (index, code) in [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111].enumerated() {
            keys[code] = "f\(index + 1)"
        }
        return keys
    }()

    /// Der Name einer Sondertaste in der Einstellungsdatei; `nil` für alle anderen Tasten.
    public static func namedKey(virtualKey: Int) -> String? {
        namedKeys[virtualKey]
    }

    /// Lässt sich das Kürzel in die Einstellungsdatei schreiben und wieder lesen?
    public static func isWritable(_ combo: KeyCombo) -> Bool {
        KeyCombo(parsing: combo.fileText) == combo
    }

    /// Das Kürzel zu einem Tastendruck. `character`: was die Taste in der aktiven Belegung ohne
    /// Zusatztasten erzeugt (so wird ⌥L zu `alt+l`). Es zählen nur ⌃ ⌥ ⇧ ⌘.
    /// `nil`, wenn die Datei die Taste nicht schreiben kann.
    public static func combo(virtualKey: Int, character: String?, modifiers: Set<KeyModifier>) -> KeyCombo? {
        let key: String
        if let named = namedKey(virtualKey: virtualKey) {
            key = named
        } else {
            guard let lowered = character?.lowercased(), lowered.count == 1,
                  !lowered.contains(where: \.isWhitespace) else { return nil }
            key = lowered
        }
        let combo = KeyCombo(modifiers: modifiers.intersection([.control, .option, .shift, .command]), key: key)
        return isWritable(combo) ? combo : nil
    }

    /// Darf das Feld dieses Kürzel übernehmen? Eine Taste, die die aktive Belegung nicht senden
    /// kann, darf stehen bleiben, wie sie war (`initial`), aber nicht zu etwas Neuem werden.
    public static func mayUse(_ combo: KeyCombo, initial: KeyCombo?, canSend: (String) -> Bool) -> Bool {
        combo == initial || canSend(combo.key)
    }

    private static let offered: [String] =
        "abcdefghijklmnopqrstuvwxyz0123456789".map(String.init)
        + ["space", "return", "tab", "delete", "esc", "left", "right", "up", "down"]
        + (1...12).map { "f\($0)" }

    /// Die Tasten der Auswahl: Buchstaben, Ziffern, Sondertasten; nur was die aktive Belegung
    /// senden kann. Die Taste, die das Kürzel schon hat, steht in jedem Fall dabei.
    public static func choices(current: String?, canSend: (String) -> Bool) -> [String] {
        var choices = offered.filter(canSend)
        if let current, !choices.contains(current) { choices.append(current) }
        return choices
    }
}
