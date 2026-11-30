import Foundation

/// Lässt die Tasten einer Kürzel-Kachel nur durch, wenn ihr Programm vorn ist.
///
/// Ist es das nicht, wartet genau ein Tastendruck, bis es nach vorn gekommen ist, höchstens
/// `timeout` Sekunden. Weitere Tipps in dieser Zeit tun nichts.
public struct AppKeyGate: Sendable {
    public enum Decision: Equatable, Sendable {
        /// Jetzt schicken.
        case send(KeyCombo)
        /// Das Programm nach vorn holen; die Tasten warten.
        case activate(bundleID: String)
        /// Es wartet schon etwas.
        case ignore
    }

    /// Das Programm ist nicht rechtzeitig nach vorn gekommen.
    public struct Expired: Equatable, Sendable {
        public let bundleID: String
        public let token: Int

        public init(bundleID: String, token: Int) {
            self.bundleID = bundleID
            self.token = token
        }
    }

    private struct Pending {
        let combo: KeyCombo
        let bundleID: String
        let token: Int
        let deadline: TimeInterval
    }

    private let timeout: TimeInterval
    private var pending: Pending?

    public init(timeout: TimeInterval = 3) {
        self.timeout = timeout
    }

    public var isWaiting: Bool { pending != nil }

    /// `token`: eine Marke des Aufrufers (etwa der Platz der Kachel); sie kommt in `Expired` zurück.
    /// Im gesperrten Zustand geht nichts und wartet nichts.
    public mutating func request(_ combo: KeyCombo, for bundleID: String, token: Int, frontmost: String?,
                                 time: TimeInterval, isLocked: Bool = false) -> Decision {
        guard pending == nil, !isLocked else { return .ignore }
        if Self.same(frontmost, bundleID) { return .send(combo) }
        pending = Pending(combo: combo, bundleID: bundleID, token: token, deadline: time + timeout)
        return .activate(bundleID: bundleID)
    }

    /// Das vorderste Programm hat gewechselt oder Zeit ist vergangen.
    /// Ist der Mac inzwischen gesperrt, sind die wartenden Tasten verworfen.
    public mutating func update(frontmost: String?, time: TimeInterval,
                                isLocked: Bool = false) -> (send: KeyCombo?, expired: Expired?) {
        guard let waiting = pending else { return (nil, nil) }
        if isLocked {
            pending = nil
            return (nil, nil)
        }
        if time >= waiting.deadline {
            pending = nil
            return (nil, Expired(bundleID: waiting.bundleID, token: waiting.token))
        }
        guard Self.same(frontmost, waiting.bundleID) else { return (nil, nil) }
        pending = nil
        return (waiting.combo, nil)
    }

    /// Wartende Tasten verwerfen (Sperre, Zurück, Seite geschlossen).
    public mutating func cancel() {
        pending = nil
    }

    private static func same(_ frontmost: String?, _ bundleID: String) -> Bool {
        frontmost?.lowercased() == bundleID.lowercased()
    }
}
