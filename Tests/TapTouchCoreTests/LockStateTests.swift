import Testing
@testable import TapTouchCore

@Suite struct LockStateTests {
    let unlocked = SessionInfo(screenLocked: false, onConsole: true)
    let locked = SessionInfo(screenLocked: true, onConsole: true)

    @Test func unlockedSessionIsNotLocked() {
        var s = LockState()
        let r1 = s.isLocked(session: unlocked)
        #expect(!r1)
    }

    @Test func sessionSayingLockedIsLocked() {
        var s = LockState()
        let r2 = s.isLocked(session: locked)
        #expect(r2)
    }

    /// Im Zweifel gesperrt.
    @Test func missingSessionIsLocked() {
        var s = LockState()
        let r3 = s.isLocked(session: nil)
        #expect(r3)
    }

    @Test func sessionInTheBackgroundIsLocked() {
        var s = LockState()
        let r4 = s.isLocked(session: SessionInfo(screenLocked: false, onConsole: false))
        #expect(r4)
    }

    /// Solange die Abfrage noch nie „gesperrt“ gesagt hat, zählt die Meldung.
    @Test func notificationAloneLocksAndUnlocks() {
        var s = LockState()
        s.notified(locked: true)
        let r5 = s.isLocked(session: unlocked)
        #expect(r5)
        s.notified(locked: false)
        let r6 = s.isLocked(session: unlocked)
        #expect(!r6)
    }

    /// Hat die Abfrage die Sperre einmal selbst gemeldet, ist sie verlässlich: Eine verpasste
    /// Entsperr-Meldung lässt das Tap dann nicht tot.
    @Test func missedUnlockNotificationDoesNotKeepTheTapDead() {
        var s = LockState()
        s.notified(locked: true)
        let r7 = s.isLocked(session: locked)
        #expect(r7)
        let r8 = s.isLocked(session: unlocked)
        #expect(!r8)
        let r9 = s.isLocked(session: unlocked)
        #expect(!r9)
    }
}
