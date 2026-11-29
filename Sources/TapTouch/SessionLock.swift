import AppKit
import CoreGraphics
import TapTouchCore

/// Weiß, ob der Mac gesperrt ist. Solange er es ist, darf das Tap nichts auslösen:
/// Sonst ließen sich Kacheln, Tasten und Zeiger am Sperrbildschirm vorbei bedienen.
final class SessionLock: NSObject {
    /// Sperren oder Entsperren wurde gemeldet.
    var onChange: (() -> Void)?
    private var state = LockState()

    override init() {
        super.init()
        // Sofort zustellen: Die App ist nie im Vordergrund, sonst käme die Meldung verzögert.
        let distributed = DistributedNotificationCenter.default()
        distributed.addObserver(self, selector: #selector(screenLocked), name: Notification.Name("com.apple.screenIsLocked"),
                                object: nil, suspensionBehavior: .deliverImmediately)
        distributed.addObserver(self, selector: #selector(screenUnlocked), name: Notification.Name("com.apple.screenIsUnlocked"),
                                object: nil, suspensionBehavior: .deliverImmediately)
        // Schneller Benutzerwechsel: Die Sitzung liegt im Hintergrund.
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(sessionChanged), name: name, object: nil)
        }
    }

    @objc private func screenLocked() {
        state.notified(locked: true)
        onChange?()
    }

    @objc private func screenUnlocked() {
        state.notified(locked: false)
        onChange?()
    }

    @objc private func sessionChanged() {
        onChange?()
    }

    /// Fragt die Sitzung frisch ab. Im Zweifel gesperrt.
    func isLocked() -> Bool {
        state.isLocked(session: Self.session)
    }

    private static var session: SessionInfo? {
        guard let info = CGSessionCopyCurrentDictionary() as? [String: Any] else { return nil }
        let locked = (info["CGSSessionScreenIsLocked"] as? NSNumber)?.boolValue ?? false
        let onConsole = (info[kCGSessionOnConsoleKey as String] as? NSNumber)?.boolValue ?? true
        return SessionInfo(screenLocked: locked, onConsole: onConsole)
    }
}
