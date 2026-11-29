/// Was die Sitzung über sich sagt.
public struct SessionInfo: Equatable, Sendable {
    public let screenLocked: Bool
    /// `false`: Ein anderer Benutzer ist am Bildschirm (schneller Benutzerwechsel).
    public let onConsole: Bool

    public init(screenLocked: Bool, onConsole: Bool) {
        self.screenLocked = screenLocked
        self.onConsole = onConsole
    }
}

/// Entscheidet aus Abfrage und Meldungen, ob der Mac gesperrt ist. Im Zweifel gesperrt.
public struct LockState {
    /// Zuletzt gemeldeter Stand.
    private var notifiedLocked = false
    /// Die Abfrage hat die Sperre schon einmal selbst gemeldet und gilt seitdem allein.
    /// Bis dahin zählt die Meldung mit, falls die Abfrage auf diesem System nichts sagt.
    private var sessionReportsLocks = false

    public init() {}

    public mutating func notified(locked: Bool) {
        notifiedLocked = locked
    }

    /// `session` ist `nil`, wenn die Abfrage nichts liefert.
    public mutating func isLocked(session: SessionInfo?) -> Bool {
        guard let session, session.onConsole else { return true }
        if session.screenLocked {
            sessionReportsLocks = true
            return true
        }
        if sessionReportsLocks {
            // Eine verpasste Entsperr-Meldung darf das Tap nicht tot lassen.
            notifiedLocked = false
        }
        return notifiedLocked
    }
}
