import Foundation

/// Was das Touchpad ausgeben kann. Bewegungen sind normiert (Anteil der
/// Touch-Fläche) und relativ; wohin der Zeiger damit kommt, entscheidet
/// der `SurfaceController`.
public enum TouchpadAction: Equatable, Sendable {
    /// Finger-Bewegung seit dem letzten Paket.
    case move(dx: Double, dy: Double)
    case buttonDown(MouseButton, clickCount: Int)
    case buttonUp(MouseButton, clickCount: Int)
    /// Bewegung des Mittelpunkts zweier Finger.
    case scroll(dx: Double, dy: Double)
}

public struct TouchpadConfig: Sendable {
    public var moveThreshold = 0.015
    public var tapMaxDuration: TimeInterval = 0.25
    /// Abheben → nächstes Aufsetzen.
    public var doubleTapWindow: TimeInterval = 0.35
    public var aspect = 0.625

    public init() {}
}

/// Reine Zustandsmaschine: Finger + Zeit → Touchpad-Aktionen.
public struct TouchpadRecognizer {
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
        /// Ein Finger liegt auf; noch offen, ob Tipp oder Bewegung.
        /// `previousTaps`: Klickzahl des Tipps kurz davor (0 = keiner).
        case pending(id: Int, start: Point, since: TimeInterval, previousTaps: Int)
        /// Ein Finger bewegt den Zeiger.
        case moving(id: Int, last: Point)
        /// Tippen-und-Ziehen: Die linke Taste ist gedrückt.
        case dragging(id: Int, last: Point)
        /// Zwei Finger liegen auf (oder lagen); noch offen, ob Tipp oder Scrollen.
        case twoFingerPending(since: TimeInterval, middle: Point, ids: Set<Int>)
        case scrolling(last: Point, ids: Set<Int>)
        /// Der Rest dieser Berührung erzeugt nichts mehr.
        case ignoringUntilLift
    }

    private let config: TouchpadConfig
    private var state: State = .idle
    /// Der letzte Tipp, auf den ein Doppeltipp oder Ziehen folgen kann.
    private var lastTap: (liftedAt: TimeInterval, count: Int)?

    public init(config: TouchpadConfig = TouchpadConfig()) {
        self.config = config
    }

    public var isButtonHeld: Bool {
        if case .dragging = state { return true }
        return false
    }

    public mutating func update(contacts: [TouchContact], time: TimeInterval) -> [TouchpadAction] {
        var actions: [TouchpadAction] = []
        switch state {
        case .idle:
            begin(contacts, time: time)

        case .pending(let id, let start, let since, let previousTaps):
            if let finger = single(contacts, id: id) {
                let now = Point(finger)
                guard distance(start, now) > config.moveThreshold else { break }
                lastTap = nil
                if previousTaps > 0 {
                    actions.append(.buttonDown(.left, clickCount: 1))
                    state = .dragging(id: id, last: now)
                } else {
                    state = .moving(id: id, last: now)
                }
                actions.append(.move(dx: now.x - start.x, dy: now.y - start.y))
            } else if contacts.isEmpty {
                if time - since <= config.tapMaxDuration {
                    let count = previousTaps == 1 ? 2 : 1
                    actions += click(.left, count: count)
                    lastTap = (time, count)
                } else {
                    lastTap = nil
                }
                state = .idle
            } else if contacts.count == 2 {
                // Der zweite Finger kam, bevor der erste sich bewegt hat: kein Linksklick.
                lastTap = nil
                state = .twoFingerPending(since: since, middle: Point(between: contacts[0], and: contacts[1]),
                                          ids: ids(contacts))
            } else {
                lastTap = nil
                begin(contacts, time: time)
            }

        case .moving(let id, let last):
            if let finger = single(contacts, id: id) {
                let now = Point(finger)
                if now.x != last.x || now.y != last.y {
                    actions.append(.move(dx: now.x - last.x, dy: now.y - last.y))
                    state = .moving(id: id, last: now)
                }
            } else if contacts.count == 1 {
                begin(contacts, time: time)
            } else {
                state = contacts.isEmpty ? .idle : .ignoringUntilLift
            }

        case .dragging(let id, let last):
            if let finger = single(contacts, id: id) {
                let now = Point(finger)
                if now.x != last.x || now.y != last.y {
                    actions.append(.move(dx: now.x - last.x, dy: now.y - last.y))
                    state = .dragging(id: id, last: now)
                }
            } else {
                actions.append(.buttonUp(.left, clickCount: 1))
                state = contacts.isEmpty ? .idle : .ignoringUntilLift
            }

        case .twoFingerPending(let since, let middle, let known):
            switch contacts.count {
            case 0:
                if time - since <= config.tapMaxDuration {
                    actions += click(.right, count: 1)
                }
                state = .idle
            case 1:
                break
            case 2:
                let now = Point(between: contacts[0], and: contacts[1])
                if ids(contacts) != known {
                    state = .twoFingerPending(since: since, middle: now, ids: ids(contacts))
                } else if distance(middle, now) > config.moveThreshold {
                    actions.append(.scroll(dx: now.x - middle.x, dy: now.y - middle.y))
                    state = .scrolling(last: now, ids: known)
                }
            default:
                state = .ignoringUntilLift
            }

        case .scrolling(let last, let known):
            switch contacts.count {
            case 0:
                state = .idle
            case 2:
                let now = Point(between: contacts[0], and: contacts[1])
                if ids(contacts) != known {
                    // Anderes Fingerpaar: neu ansetzen statt springen.
                    state = .scrolling(last: now, ids: ids(contacts))
                } else if now.x != last.x || now.y != last.y {
                    actions.append(.scroll(dx: now.x - last.x, dy: now.y - last.y))
                    state = .scrolling(last: now, ids: known)
                }
            default:
                state = .ignoringUntilLift
            }

        case .ignoringUntilLift:
            if contacts.isEmpty { state = .idle }
        }
        return actions
    }

    /// Lässt eine gedrückte Taste los und setzt den Zustand auf Ruhe.
    public mutating func cancel() -> [TouchpadAction] {
        defer {
            state = .idle
            lastTap = nil
        }
        return isButtonHeld ? [.buttonUp(.left, clickCount: 1)] : []
    }

    /// Der einzige aufliegende Finger, wenn er die erwartete ID hat.
    private func single(_ contacts: [TouchContact], id: Int) -> TouchContact? {
        contacts.count == 1 && contacts[0].id == id ? contacts[0] : nil
    }

    private func ids(_ contacts: [TouchContact]) -> Set<Int> {
        Set(contacts.map(\.id))
    }

    /// Eine neue Berührung beginnt.
    private mutating func begin(_ contacts: [TouchContact], time: TimeInterval) {
        switch contacts.count {
        case 0:
            state = .idle
        case 1:
            var previousTaps = 0
            if let tap = lastTap, time - tap.liftedAt <= config.doubleTapWindow {
                previousTaps = tap.count
            }
            lastTap = nil
            state = .pending(id: contacts[0].id, start: Point(contacts[0]), since: time, previousTaps: previousTaps)
        case 2:
            lastTap = nil
            state = .twoFingerPending(since: time, middle: Point(between: contacts[0], and: contacts[1]),
                                      ids: ids(contacts))
        default:
            lastTap = nil
            state = .ignoringUntilLift
        }
    }

    private func distance(_ a: Point, _ b: Point) -> Double {
        let dx = b.x - a.x
        let dy = (b.y - a.y) * config.aspect
        return (dx * dx + dy * dy).squareRoot()
    }

    private func click(_ button: MouseButton, count: Int) -> [TouchpadAction] {
        [.buttonDown(button, clickCount: count), .buttonUp(button, clickCount: count)]
    }
}
