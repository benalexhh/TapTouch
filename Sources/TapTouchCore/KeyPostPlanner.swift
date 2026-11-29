/// Ein Ereignis, wie es ans System geschickt wird, mit genau diesen Sondertasten markiert.
public struct PostedKey: Equatable, Sendable {
    public enum Kind: Sendable {
        case keyDown, keyUp
        /// Nur der Zustand der Sondertasten ändert sich.
        case flagsChanged
    }

    public let kind: Kind
    public let keyCode: UInt16
    public let modifiers: Set<KeyModifier>
    public let isRepeat: Bool

    public init(kind: Kind, keyCode: UInt16, modifiers: Set<KeyModifier>, isRepeat: Bool = false) {
        self.kind = kind
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.isRepeat = isRepeat
    }
}

public extension PostedKey {
    private static let arrowKeyCodes: Set<UInt16> = [123, 124, 125, 126]
    /// F1–F20 sowie Pos1, Ende, Bild auf/ab und Entfernen.
    private static let functionKeyCodes: Set<UInt16> = [
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111,
        105, 107, 113, 106, 64, 79, 80, 90,
        115, 119, 116, 121, 117,
    ]

    /// Echte Funktions- und Pfeiltasten tragen die fn-Markierung. Die Systemkürzel
    /// (F11 = Schreibtisch zeigen, ctrl+↑ = Mission Control) verlangen sie.
    var carriesFunctionFlag: Bool {
        kind != .flagsChanged && (Self.functionKeyCodes.contains(keyCode) || Self.arrowKeyCodes.contains(keyCode))
    }

    /// Echte Pfeiltasten tragen zusätzlich die Ziffernblock-Markierung.
    var carriesNumericPadFlag: Bool {
        kind != .flagsChanged && Self.arrowKeyCodes.contains(keyCode)
    }
}

/// Übersetzt Tasten-Ereignisse in das, was gesendet wird.
///
/// macOS merkt sich die Sondertasten-Markierung jedes gesendeten Ereignisses als Systemzustand,
/// bis ein weiteres Ereignis sie überschreibt (am Gerät gemessen). Ein Tastendruck mit einer nur
/// vorgemerkten Sondertaste oder mit Feststelltaste ließe diese sonst systemweit „hängen“:
/// Alle folgenden Tasten erbten sie. Deshalb trägt jedes Ereignis seine Sondertasten ausdrücklich,
/// und nach einem solchen Tastendruck stellt ein eigenes Ereignis den wahren Zustand wieder her.
public struct KeyPostPlanner {
    /// Sondertasten, auf denen gerade ein Finger liegt.
    private var held: Set<KeyModifier> = []
    /// Code für das Wiederherstellen des Zustands: linke Umschalttaste.
    private static let resyncKeyCode: UInt16 = 56

    public init() {}

    public mutating func plan(_ event: KeyEvent) -> [PostedKey] {
        switch event {
        case .modifierDown(let modifier, let keyCode):
            held.insert(modifier)
            return [PostedKey(kind: .flagsChanged, keyCode: keyCode, modifiers: held)]
        case .modifierUp(let modifier, let keyCode):
            held.remove(modifier)
            return [PostedKey(kind: .flagsChanged, keyCode: keyCode, modifiers: held)]
        case .down(let keyCode, let modifiers, let isRepeat):
            return [PostedKey(kind: .keyDown, keyCode: keyCode, modifiers: modifiers, isRepeat: isRepeat)]
        case .up(let keyCode, let modifiers):
            var posted = [PostedKey(kind: .keyUp, keyCode: keyCode, modifiers: modifiers)]
            if modifiers != held {
                posted.append(PostedKey(kind: .flagsChanged, keyCode: Self.resyncKeyCode, modifiers: held))
            }
            return posted
        }
    }
}
