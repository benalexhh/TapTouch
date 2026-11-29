import Foundation

public enum MouseButton: Sendable {
    case left, right
}

/// Was der Erkenner ausgeben kann. Alle Koordinaten normiert 0…1.
public enum GestureAction: Equatable, Sendable {
    case buttonDown(MouseButton, x: Double, y: Double, clickCount: Int)
    case buttonUp(MouseButton, x: Double, y: Double, clickCount: Int)
    /// Nur zwischen `buttonDown(.left)` und `buttonUp(.left)`.
    case drag(x: Double, y: Double)
    /// Finger-Bewegung seit dem letzten Paket.
    case scroll(dx: Double, dy: Double, x: Double, y: Double)
    /// Alle Finger oben und das Doppeltipp-Fenster ist abgelaufen.
    case sequenceEnded
}

public struct GestureConfig: Sendable {
    /// Anteil der Breite; ca. 3 mm.
    public var moveThreshold = 0.015
    public var longPress: TimeInterval = 0.6
    public var doubleTapWindow: TimeInterval = 0.35
    public var doubleTapDistance = 0.05
    /// Höhe/Breite der Touch-Fläche; dy wird vor der Distanz damit multipliziert.
    public var aspect = 0.625

    public init() {}
}

/// Reine Zustandsmaschine: Finger + Zeit → Aktionen.
public struct GestureRecognizer {
    private struct Point {
        var x: Double
        var y: Double

        init(_ contact: TouchContact) {
            x = contact.x
            y = contact.y
        }

        /// Mittelpunkt zweier Finger.
        init(between a: TouchContact, and b: TouchContact) {
            x = (a.x + b.x) / 2
            y = (a.y + b.y) / 2
        }
    }

    private enum State {
        case idle
        /// Ein Finger liegt auf; noch offen, was daraus wird.
        /// `doubleOf`: Position des ersten Tipps, wenn dies der zweite eines Doppeltipps wäre.
        case pending(start: Point, since: TimeInterval, doubleOf: Point?)
        /// Zwei Finger liegen auf (oder lagen); noch offen, ob Tipp oder Scrollen.
        /// `middle`: Mittelpunkt beider Finger beim Aufsetzen des zweiten.
        case twoFingerPending(start: Point, since: TimeInterval, middle: Point)
        /// Zwei Finger scrollen. `anchor` bleibt fest, damit das Ziel nicht wechselt.
        case scrolling(anchor: Point, last: Point)
        /// Linke Taste ist gedrückt.
        case dragging(last: Point)
        /// Der Rest dieser Berührung erzeugt nichts mehr.
        case ignoringUntilLift
        /// Alle Finger oben. `tap`: Position eines einfachen Tipps, auf den ein Doppeltipp folgen kann.
        case afterLift(liftedAt: TimeInterval, tap: Point?)
    }

    private let config: GestureConfig
    private var state: State = .idle

    public init(config: GestureConfig = GestureConfig()) {
        self.config = config
    }

    /// Kein Finger, kein offener Timer.
    public var isIdle: Bool {
        if case .idle = state { return true }
        return false
    }

    public mutating func update(contacts: [TouchContact], time: TimeInterval) -> [GestureAction] {
        var actions = tick(time: time)
        switch state {
        case .idle:
            begin(contacts, time: time, previousTap: nil)

        case .afterLift(_, let tap):
            begin(contacts, time: time, previousTap: tap)

        case .pending(let start, let since, let doubleOf):
            switch contacts.count {
            case 0:
                if let first = doubleOf {
                    actions += click(.left, at: first, count: 2)
                    state = .afterLift(liftedAt: time, tap: nil)
                } else {
                    actions += click(.left, at: start, count: 1)
                    state = .afterLift(liftedAt: time, tap: start)
                }
            case 1:
                let now = Point(contacts[0])
                if distance(start, now) > config.moveThreshold {
                    actions.append(.buttonDown(.left, x: start.x, y: start.y, clickCount: 1))
                    actions.append(.drag(x: now.x, y: now.y))
                    state = .dragging(last: now)
                }
            case 2:
                state = .twoFingerPending(start: start, since: since,
                                          middle: Point(between: contacts[0], and: contacts[1]))
            default:
                state = .ignoringUntilLift
            }

        case .twoFingerPending(let start, let since, let middle):
            switch contacts.count {
            case 0:
                if time - since < config.longPress {
                    actions += click(.right, at: start, count: 1)
                }
                state = .afterLift(liftedAt: time, tap: nil)
            case 1:
                break
            case 2:
                let now = Point(between: contacts[0], and: contacts[1])
                if distance(middle, now) > config.moveThreshold {
                    actions.append(.scroll(dx: now.x - middle.x, dy: now.y - middle.y, x: middle.x, y: middle.y))
                    state = .scrolling(anchor: middle, last: now)
                }
            default:
                state = .ignoringUntilLift
            }

        case .scrolling(let anchor, let last):
            switch contacts.count {
            case 0:
                state = .afterLift(liftedAt: time, tap: nil)
            case 2:
                let now = Point(between: contacts[0], and: contacts[1])
                if now.x != last.x || now.y != last.y {
                    actions.append(.scroll(dx: now.x - last.x, dy: now.y - last.y, x: anchor.x, y: anchor.y))
                    state = .scrolling(anchor: anchor, last: now)
                }
            default:
                state = .ignoringUntilLift
            }

        case .dragging(let last):
            switch contacts.count {
            case 0:
                actions.append(.buttonUp(.left, x: last.x, y: last.y, clickCount: 1))
                state = .afterLift(liftedAt: time, tap: nil)
            case 1:
                let now = Point(contacts[0])
                if now.x != last.x || now.y != last.y {
                    actions.append(.drag(x: now.x, y: now.y))
                    state = .dragging(last: now)
                }
            default:
                actions.append(.buttonUp(.left, x: last.x, y: last.y, clickCount: 1))
                state = .ignoringUntilLift
            }

        case .ignoringUntilLift:
            if contacts.isEmpty {
                state = .afterLift(liftedAt: time, tap: nil)
            }
        }
        return actions
    }

    /// Zeit vergeht ohne neues Paket.
    public mutating func tick(time: TimeInterval) -> [GestureAction] {
        switch state {
        case .pending(let start, let since, _) where time - since >= config.longPress:
            state = .ignoringUntilLift
            return click(.right, at: start, count: 1)
        case .afterLift(let liftedAt, _) where time - liftedAt >= config.doubleTapWindow:
            state = .idle
            return [.sequenceEnded]
        default:
            return []
        }
    }

    /// Lässt eine gedrückte Taste los und setzt den Zustand auf Ruhe.
    public mutating func cancel() -> [GestureAction] {
        defer { state = .idle }
        if case .dragging(let last) = state {
            return [.buttonUp(.left, x: last.x, y: last.y, clickCount: 1)]
        }
        return []
    }

    /// Eine neue Berührung beginnt (aus der Ruhe oder nach dem Abheben).
    private mutating func begin(_ contacts: [TouchContact], time: TimeInterval, previousTap: Point?) {
        switch contacts.count {
        case 0:
            break
        case 1:
            let start = Point(contacts[0])
            let isSecondTap = previousTap.map { distance($0, start) <= config.doubleTapDistance } ?? false
            state = .pending(start: start, since: time, doubleOf: isSecondTap ? previousTap : nil)
        case 2:
            state = .twoFingerPending(start: Point(contacts[0]), since: time,
                                      middle: Point(between: contacts[0], and: contacts[1]))
        default:
            state = .ignoringUntilLift
        }
    }

    private func distance(_ a: Point, _ b: Point) -> Double {
        let dx = b.x - a.x
        let dy = (b.y - a.y) * config.aspect
        return (dx * dx + dy * dy).squareRoot()
    }

    private func click(_ button: MouseButton, at p: Point, count: Int) -> [GestureAction] {
        [.buttonDown(button, x: p.x, y: p.y, clickCount: count),
         .buttonUp(button, x: p.x, y: p.y, clickCount: count)]
    }
}
