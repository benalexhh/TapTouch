import Foundation

/// Was die Tastatur an das System weitergibt.
public enum KeyEvent: Equatable, Sendable {
    case down(keyCode: UInt16, modifiers: Set<KeyModifier>, isRepeat: Bool)
    case up(keyCode: UInt16, modifiers: Set<KeyModifier>)
    /// Eine echte Sondertaste wird gedrückt (Finger liegt auf).
    case modifierDown(KeyModifier, keyCode: UInt16)
    case modifierUp(KeyModifier, keyCode: UInt16)
}

public struct KeyboardConfig: Sendable {
    public var repeatDelay: TimeInterval = 0.5
    public var repeatInterval: TimeInterval = 1.0 / 12.0

    public init() {}
}

/// Reine Zustandsmaschine: Finger + Zeit → Tasten-Ereignisse.
public struct KeyboardState {
    private let layout: KeyboardLayout
    private let config: KeyboardConfig

    /// Finger-ID → Tasten-ID; `nil` = dieser Finger tut bis zum Abheben nichts.
    private var fingers: [Int: Int?] = [:]
    /// Tasten-ID → Anzahl der Finger darauf.
    private var fingerCounts: [Int: Int] = [:]

    /// Sondertaste → Anzahl der Finger auf ihren Tasten (links und rechts zählen zusammen).
    private var modifierCounts: [KeyModifier: Int] = [:]
    /// Mit welchem Tastencode die gehaltene Sondertaste gemeldet wurde.
    private var modifierKeyCodes: [KeyModifier: UInt16] = [:]
    /// Gehaltene Sondertasten, seit deren Aufsetzen noch keine andere Taste gedrückt wurde.
    private var untouchedModifiers: Set<KeyModifier> = []
    public private(set) var armedModifiers: Set<KeyModifier> = []
    public private(set) var isCapsLockOn = false

    /// Vorgemerkte Sondertasten, die diese Taste beim Drücken verbraucht hat. Sie gelten für
    /// diese Taste bis zum Loslassen; gehaltene Sondertasten zählen dagegen immer aktuell.
    private var armedAtDown: [Int: Set<KeyModifier>] = [:]
    private var repeatingKeyID: Int?
    private var nextRepeat: TimeInterval = 0

    public init(layout: KeyboardLayout = .standard, config: KeyboardConfig = KeyboardConfig()) {
        self.layout = layout
        self.config = config
    }

    public var pressedKeyIDs: Set<Int> { Set(fingerCounts.keys) }
    /// Sondertasten, auf denen ein Finger liegt.
    public var heldModifiers: Set<KeyModifier> { Set(modifierCounts.keys) }
    /// Für die Beschriftung: gehalten, vorgemerkt und die eingerastete Feststelltaste.
    public var activeModifiers: Set<KeyModifier> {
        heldModifiers.union(armedModifiers).union(isCapsLockOn ? [.capsLock] : [])
    }
    public var needsTicks: Bool { repeatingKeyID != nil }
    /// Womit jede gedrückte Zeichen- oder Funktionstaste gerade wirkt (für Blase und Beschriftung).
    public var pressedKeyModifiers: [Int: Set<KeyModifier>] {
        armedAtDown.mapValues { currentModifiers(armed: $0) }
    }

    public mutating func update(contacts: [TouchContact], time: TimeInterval) -> [KeyEvent] {
        var events: [KeyEvent] = []

        // Abgehobene Finger zuerst, in der Reihenfolge ihrer Tasten.
        let present = Set(contacts.map(\.id))
        let lifted = fingers.filter { !present.contains($0.key) }
        for id in lifted.keys { fingers[id] = nil }
        for keyID in lifted.values.compactMap({ $0 }).sorted() {
            events += release(keyID)
        }

        // Neue Finger in der Reihenfolge des Pakets.
        for contact in contacts where fingers[contact.id] == nil {
            guard let key = layout.key(atX: contact.x, y: contact.y) else {
                fingers[contact.id] = .some(nil)
                continue
            }
            fingers[contact.id] = key.id
            events += press(key, time: time)
        }
        return events
    }

    /// Zeit vergeht ohne neues Paket: Tastenwiederholung. Höchstens ein Ereignis je Aufruf.
    public mutating func tick(time: TimeInterval) -> [KeyEvent] {
        guard let keyID = repeatingKeyID, time >= nextRepeat else { return [] }
        // Vom geplanten Termin weiterzählen, damit grobe Ticks das Tempo nicht verlangsamen;
        // nach einer langen Pause neu ansetzen statt nachzuholen.
        nextRepeat += config.repeatInterval
        if time >= nextRepeat { nextRepeat = time + config.repeatInterval }
        let modifiers = currentModifiers(armed: armedAtDown[keyID] ?? [])
        return [.down(keyCode: layout.keys[keyID].keyCode, modifiers: modifiers, isRepeat: true)]
    }

    /// Lässt alle Tasten und Sondertasten los und löscht Vormerkungen. Aufliegende Finger
    /// tun danach bis zum Abheben nichts. Die Feststelltaste bleibt, wie sie ist.
    public mutating func releaseAll() -> [KeyEvent] {
        var events: [KeyEvent] = []
        var modifierEvents: [KeyEvent] = []
        for keyID in fingerCounts.keys.sorted() {
            fingerCounts[keyID] = 1
            let released = release(keyID)
            if case .modifier = layout.keys[keyID].role {
                modifierEvents += released
            } else {
                events += released
            }
        }
        // Sondertasten mit mehreren Fingern (links und rechts) sicher ganz loslassen.
        for modifier in modifierCounts.keys {
            modifierCounts[modifier] = nil
            if let keyCode = modifierKeyCodes.removeValue(forKey: modifier) {
                modifierEvents.append(.modifierUp(modifier, keyCode: keyCode))
            }
        }
        armedModifiers = []
        untouchedModifiers = []
        repeatingKeyID = nil
        for id in fingers.keys { fingers[id] = .some(nil) }
        return events + modifierEvents
    }

    /// Das Gerät ist weg: Es kommt kein „abgehoben“ mehr. Nach `releaseAll()` aufrufen.
    public mutating func forgetFingers() {
        fingers.removeAll()
    }

    private mutating func press(_ key: KeyboardKey, time: TimeInterval) -> [KeyEvent] {
        fingerCounts[key.id, default: 0] += 1
        guard fingerCounts[key.id] == 1 else { return [] }

        switch key.role {
        case .modifier(let modifier):
            modifierCounts[modifier, default: 0] += 1
            guard modifierCounts[modifier] == 1 else { return [] }
            modifierKeyCodes[modifier] = key.keyCode
            untouchedModifiers.insert(modifier)
            return [.modifierDown(modifier, keyCode: key.keyCode)]

        case .capsLock:
            // Rastet in der Tastatur selbst ein; als erzeugte Taste wirkte sie nur, solange gehalten.
            isCapsLockOn.toggle()
            // Wie jede andere Taste: beendet eine laufende Wiederholung, und eine gerade
            // gehaltene Sondertaste gilt als benutzt.
            repeatingKeyID = nil
            untouchedModifiers = []
            return []

        case .character, .function:
            let modifiers = activeModifiers
            armedAtDown[key.id] = armedModifiers
            // Vorgemerkte Sondertasten gelten für genau diesen Tastendruck.
            armedModifiers = []
            // Gehaltene Sondertasten wurden jetzt benutzt und werden beim Loslassen nicht vorgemerkt.
            untouchedModifiers = []
            if key.keyCode == Self.escapeKeyCode {
                repeatingKeyID = nil
            } else {
                repeatingKeyID = key.id
                nextRepeat = time + config.repeatDelay
            }
            return [.down(keyCode: key.keyCode, modifiers: modifiers, isRepeat: false)]
        }
    }

    private mutating func release(_ keyID: Int) -> [KeyEvent] {
        guard let count = fingerCounts[keyID] else { return [] }
        if count > 1 {
            fingerCounts[keyID] = count - 1
            return []
        }
        fingerCounts[keyID] = nil
        let key = layout.keys[keyID]

        switch key.role {
        case .modifier(let modifier):
            guard let held = modifierCounts[modifier] else { return [] }
            if held > 1 {
                modifierCounts[modifier] = held - 1
                return []
            }
            modifierCounts[modifier] = nil
            let keyCode = modifierKeyCodes.removeValue(forKey: modifier) ?? key.keyCode
            if untouchedModifiers.remove(modifier) != nil {
                // Nur angetippt: für den nächsten Tastendruck vormerken, oder die Vormerkung aufheben.
                if armedModifiers.remove(modifier) == nil {
                    armedModifiers.insert(modifier)
                }
            }
            return [.modifierUp(modifier, keyCode: keyCode)]

        case .capsLock:
            return []

        case .character, .function:
            if repeatingKeyID == keyID { repeatingKeyID = nil }
            let modifiers = currentModifiers(armed: armedAtDown.removeValue(forKey: keyID) ?? [])
            return [.up(keyCode: key.keyCode, modifiers: modifiers)]
        }
    }

    /// Die jetzt gehaltenen Sondertasten, die Feststelltaste und die für diese Taste verbrauchten Vormerkungen.
    private func currentModifiers(armed: Set<KeyModifier>) -> Set<KeyModifier> {
        heldModifiers.union(armed).union(isCapsLockOn ? [.capsLock] : [])
    }

    private static let escapeKeyCode: UInt16 = 53
}
