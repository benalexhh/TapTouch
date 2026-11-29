import Foundation

/// Was die Steuerung auslöst.
public enum ControlEvent: Equatable, Sendable {
    case tileTriggered(Int)
    case volumeChanged(Double)
    case muteToggled
    case mediaKey(MediaKey)
    /// Eine Kachel wurde am Tap an eine andere Stelle gezogen; `to` ist ihr Platz danach.
    case tileMoved(from: Int, to: Int)
}

/// Eine abgehobene Kachel unter dem Finger.
public struct TileDrag: Equatable, Sendable {
    /// Ihr Platz vor dem Abheben.
    public let from: Int
    /// Der Platz, an dem sie beim Loslassen landet.
    public let target: Int
    /// Wo der Finger ist, als Anteil der Oberfläche.
    public let x: Double
    public let y: Double

    public init(from: Int, target: Int, x: Double, y: Double) {
        self.from = from
        self.target = target
        self.x = x
        self.y = y
    }
}

public struct ControlStateConfig: Sendable {
    /// Liegt ein Finger länger auf einer Kachel, der Stumm- oder einer Wiedergabetaste,
    /// löst sie nicht mehr aus.
    public var tileMaxHold: TimeInterval = 0.8
    /// Ab so vielen Fingern zugleich gilt es als abgelegte Hand: Die obere Zeile nimmt dann
    /// keinen neuen Finger an. Zwei Finger bleiben möglich (Regler ziehen und etwas antippen).
    public var handFingerCount = 3
    public var repeatDelay: TimeInterval = 0.5
    public var repeatInterval: TimeInterval = 0.15

    public init() {}
}

/// Reine Zustandsmaschine: Finger + Zeit → Ereignisse der Steuerung.
public struct ControlState {
    private struct Touch {
        let element: ControlElement
        let since: TimeInterval
        var x: Double
        var y: Double
        /// Kachel-Finger, während dessen Berührung ein zweiter im Raster lag: löst nicht mehr aus.
        var isPoisoned = false
        /// Der Finger hat seine Kachel verlassen oder es lag ein zweiter Finger auf der
        /// Oberfläche: Die Kachel hebt sich nicht mehr ab.
        var cannotLift = false
    }

    private let layout: ControlLayout
    private let config: ControlStateConfig

    /// Kacheln ab diesem Index gibt es nicht.
    public var tileCount: Int
    /// `false`: Kacheln heben sich nicht ab (die Reihenfolge ließe sich gerade nicht speichern).
    public var allowsReorder = true
    /// Die gerade abgehobene Kachel; zum Zeichnen.
    public private(set) var drag: TileDrag?
    private var dragFinger: Int?

    /// Finger-ID → Berührung; `nil` = dieser Finger tut bis zum Abheben nichts.
    private var touches: [Int: Touch?] = [:]
    /// Nur der zuerst aufgesetzte Regler-Finger zählt.
    private var volumeFinger: Int?
    private var lastVolume: Double?
    private var repeatingFinger: Int?
    private var nextRepeat: TimeInterval = 0
    private var now: TimeInterval = 0

    public init(layout: ControlLayout = .standard, config: ControlStateConfig = ControlStateConfig()) {
        self.layout = layout
        self.config = config
        self.tileCount = layout.tileCapacity
    }

    /// Zum Hervorheben: Elemente, auf denen ein Finger liegt. Kacheln nur, solange sie noch auslösen könnten.
    public var pressed: Set<ControlElement> {
        var result: Set<ControlElement> = []
        for (id, touch) in touches {
            guard let touch else { continue }
            switch touch.element {
            case .tile:
                if canStillTrigger(touch) { result.insert(touch.element) }
            case .volume:
                if id == volumeFinger { result.insert(.volume) }
            case .media(.brightnessDown), .media(.brightnessUp):
                result.insert(touch.element)
            case .mute, .media:
                if canStillTrigger(touch) { result.insert(touch.element) }
            }
        }
        return result
    }

    /// Solange eine Helligkeitstaste gehalten wird oder eine Kachel noch aus der Hervorhebung fallen muss.
    public var needsTicks: Bool {
        if repeatingFinger != nil { return true }
        return touches.values.contains { touch in
            guard let touch else { return false }
            switch touch.element {
            case .volume, .media(.brightnessDown), .media(.brightnessUp): return false
            case .tile, .mute, .media: return canStillTrigger(touch)
            }
        }
    }

    public mutating func update(contacts: [TouchContact], time: TimeInterval,
                                otherFingersDown: Bool = false) -> [ControlEvent] {
        now = time
        var events: [ControlEvent] = []

        // Ein Finger außerhalb der Inhaltsfläche zählt wie ein zweiter Finger.
        if otherFingersDown, drag != nil { cancel() }

        // Abgehobene Finger.
        let present = Set(contacts.map(\.id))
        for id in touches.keys.filter({ !present.contains($0) }).sorted() {
            if id == dragFinger {
                // Ablegen: Die gezogene Kachel löst nie aus, sie meldet nur ihren neuen Platz.
                if let drag, drag.target != drag.from {
                    events.append(.tileMoved(from: drag.from, to: drag.target))
                }
                drag = nil
                dragFinger = nil
            } else if let touch = touches[id] ?? nil {
                events += lift(id, touch)
            }
            touches[id] = nil
        }

        for contact in contacts {
            if let known = touches[contact.id] {
                // Bewegung eines bekannten Fingers.
                guard var touch = known else { continue }
                touch.x = contact.x
                touch.y = contact.y
                if !isInside(touch) { touch.cannotLift = true }
                touches[contact.id] = touch
                if contact.id == volumeFinger {
                    events += volumeEvent(atX: contact.x)
                }
                if contact.id == dragFinger, let current = drag {
                    drag = TileDrag(from: current.from, target: nearestTile(toX: contact.x, y: contact.y),
                                    x: contact.x, y: contact.y)
                }
            } else if drag != nil {
                // Ein zweiter Finger während des Ziehens bricht ab; keiner der Finger tut noch etwas.
                cancel()
                touches[contact.id] = .some(nil)
            } else {
                events += land(contact, time: time, isPartOfHand: contacts.count >= config.handFingerCount)
            }
        }
        // Nach dem Aufsetzen prüfen, damit es auch den Finger trifft, der gerade erst gelandet ist.
        if touches.count > 1 || otherFingersDown { forbidLifting() }
        liftTileIfHeldLongEnough()
        return events
    }

    /// Hebt die Kachel ab, wenn genau ein Finger lange genug ruhig auf ihr liegt.
    private mutating func liftTileIfHeldLongEnough() {
        guard drag == nil, allowsReorder, touches.count == 1, let (id, entry) = touches.first, let touch = entry,
              case .tile(let index) = touch.element, !touch.cannotLift, !touch.isPoisoned, isInside(touch),
              now - touch.since > config.tileMaxHold else { return }
        dragFinger = id
        drag = TileDrag(from: index, target: index, x: touch.x, y: touch.y)
    }

    private mutating func forbidLifting() {
        for id in touches.keys { touches[id]??.cannotLift = true }
    }

    /// Der Platz im Raster, dessen Mitte dem Punkt am nächsten liegt. Ein leerer Platz hinter
    /// der letzten Kachel heißt „ans Ende“.
    private func nearestTile(toX x: Double, y: Double) -> Int {
        func distance(_ index: Int) -> Double {
            let frame = layout.frame(of: .tile(index))
            return (frame.midX - x) * (frame.midX - x) + (frame.midY - y) * (frame.midY - y)
        }
        let slot = (0..<layout.tileCapacity).min { distance($0) < distance($1) } ?? 0
        return max(min(slot, tileCount - 1), 0)
    }

    /// Zeit vergeht ohne neues Paket: Wiederholung der Helligkeitstaste. Höchstens ein Ereignis je Aufruf.
    public mutating func tick(time: TimeInterval) -> [ControlEvent] {
        now = time
        liftTileIfHeldLongEnough()
        guard let id = repeatingFinger, let touch = touches[id] ?? nil, case .media(let key) = touch.element,
              time >= nextRepeat else { return [] }
        nextRepeat += config.repeatInterval
        if time >= nextRepeat { nextRepeat = time + config.repeatInterval }
        return [.mediaKey(key)]
    }

    /// Verwirft alle Berührungen, ohne etwas auszulösen. Aufliegende Finger tun bis zum Abheben nichts.
    public mutating func cancel() {
        for id in touches.keys { touches[id] = .some(nil) }
        volumeFinger = nil
        lastVolume = nil
        repeatingFinger = nil
        drag = nil
        dragFinger = nil
    }

    /// Das Gerät ist weg oder die Finger wurden anderswo verworfen: Es kommt kein „abgehoben“ mehr.
    public mutating func forgetFingers() {
        touches.removeAll()
        volumeFinger = nil
        lastVolume = nil
        repeatingFinger = nil
        drag = nil
        dragFinger = nil
    }

    private mutating func land(_ contact: TouchContact, time: TimeInterval, isPartOfHand: Bool) -> [ControlEvent] {
        guard let element = layout.element(atX: contact.x, y: contact.y), exists(element) else {
            touches[contact.id] = .some(nil)
            return []
        }
        // Regler und Helligkeit wirken schon beim Aufsetzen; eine abgelegte Hand darf das nicht.
        // (Kacheln schützen sich selbst über den zweiten Finger im Raster.)
        if isPartOfHand, !isTile(element) {
            touches[contact.id] = .some(nil)
            return []
        }
        var touch = Touch(element: element, since: time, x: contact.x, y: contact.y)

        switch element {
        case .tile:
            // Ein zweiter Finger im Raster: Keiner der beiden löst mehr aus (abgelegte Hand).
            let otherTileFingers = touches.filter { entry in
                if let other = entry.value, case .tile = other.element { return true }
                return false
            }
            if !otherTileFingers.isEmpty {
                touch.isPoisoned = true
                for id in otherTileFingers.keys {
                    touches[id]??.isPoisoned = true
                }
            }
            touches[contact.id] = touch
            return []

        case .volume:
            touches[contact.id] = touch
            guard volumeFinger == nil else { return [] }
            volumeFinger = contact.id
            lastVolume = nil
            return volumeEvent(atX: contact.x)

        case .media(.brightnessDown), .media(.brightnessUp):
            touches[contact.id] = touch
            repeatingFinger = contact.id
            nextRepeat = time + config.repeatDelay
            guard case .media(let key) = element else { return [] }
            return [.mediaKey(key)]

        case .mute, .media:
            touches[contact.id] = touch
            return []
        }
    }

    private mutating func lift(_ id: Int, _ touch: Touch) -> [ControlEvent] {
        if id == volumeFinger {
            volumeFinger = nil
            lastVolume = nil
        }
        if id == repeatingFinger {
            repeatingFinger = nil
        }
        switch touch.element {
        case .tile(let index):
            return canStillTrigger(touch) ? [.tileTriggered(index)] : []
        case .mute:
            return canStillTrigger(touch) ? [.muteToggled] : []
        case .media(.brightnessDown), .media(.brightnessUp), .volume:
            return []
        case .media(let key):
            return canStillTrigger(touch) ? [.mediaKey(key)] : []
        }
    }

    private mutating func volumeEvent(atX x: Double) -> [ControlEvent] {
        let value = layout.volume(atX: x)
        guard value != lastVolume else { return [] }
        lastVolume = value
        return [.volumeChanged(value)]
    }

    private func exists(_ element: ControlElement) -> Bool {
        if case .tile(let index) = element { return index < tileCount }
        return true
    }

    private func isTile(_ element: ControlElement) -> Bool {
        if case .tile = element { return true }
        return false
    }

    private func isInside(_ touch: Touch) -> Bool {
        layout.element(atX: touch.x, y: touch.y) == touch.element
    }

    private func canStillTrigger(_ touch: Touch) -> Bool {
        !touch.isPoisoned && isInside(touch) && now - touch.since <= config.tileMaxHold
    }
}
