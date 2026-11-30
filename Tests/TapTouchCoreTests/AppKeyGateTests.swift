import Testing
@testable import TapTouchCore

@Suite struct AppKeyGateTests {
    let j = TileAction.keys(KeyCombo(modifiers: [], key: "j"))
    let l = TileAction.keys(KeyCombo(modifiers: [], key: "l"))
    let chrome = "com.google.Chrome"

    @Test func sendsAtOnceWhenTheAppIsInFront() {
        var gate = AppKeyGate()
        let result1 = gate.request(j, for: chrome, token: 1, frontmost: "COM.google.chrome", time: 0)
        #expect(result1 == .send(j))
        #expect(!gate.isWaiting)
    }

    @Test(arguments: ["com.apple.mail", nil] as [String?])
    func bringsTheAppForwardFirst(frontmost: String?) {
        var gate = AppKeyGate()
        let result2 = gate.request(j, for: chrome, token: 1, frontmost: frontmost, time: 0)
        #expect(result2 == .activate(bundleID: chrome))
        #expect(gate.isWaiting)
    }

    @Test func sendsOnceWhenTheAppArrives() {
        var gate = AppKeyGate()
        _ = gate.request(j, for: chrome, token: 1, frontmost: "com.apple.mail", time: 10)
        let early = gate.update(frontmost: "com.apple.mail", time: 10.5)
        #expect(early.send == nil && early.expired == nil)
        let arrived = gate.update(frontmost: chrome, time: 11)
        #expect(arrived.send == j)
        #expect(arrived.expired == nil)
        #expect(!gate.isWaiting)
        let again = gate.update(frontmost: chrome, time: 11.1)
        #expect(again.send == nil && again.expired == nil)
    }

    @Test func givesUpAfterThreeSeconds() {
        var gate = AppKeyGate()
        _ = gate.request(j, for: chrome, token: 7, frontmost: "com.apple.mail", time: 10)
        let before = gate.update(frontmost: "com.apple.mail", time: 12.9)
        #expect(before.send == nil && before.expired == nil)
        let late = gate.update(frontmost: "com.apple.mail", time: 13)
        #expect(late.send == nil)
        #expect(late.expired == AppKeyGate.Expired(bundleID: chrome, token: 7))
        #expect(!gate.isWaiting)
        let after = gate.update(frontmost: chrome, time: 13.5)
        #expect(after.send == nil && after.expired == nil)
    }

    @Test func anAppThatArrivesExactlyAtTheDeadlineIsTooLate() {
        var gate = AppKeyGate()
        _ = gate.request(j, for: chrome, token: 7, frontmost: nil, time: 0)
        let late = gate.update(frontmost: chrome, time: 3)
        #expect(late.send == nil)
        #expect(late.expired != nil)
    }

    @Test func furtherRequestsWhileWaitingAreIgnored() {
        var gate = AppKeyGate()
        _ = gate.request(j, for: chrome, token: 1, frontmost: "com.apple.mail", time: 0)
        let result3 = gate.request(l, for: chrome, token: 2, frontmost: "com.apple.mail", time: 0.2)
        #expect(result3 == .ignore)
        let result4 = gate.request(l, for: chrome, token: 2, frontmost: chrome, time: 0.3)
        #expect(result4 == .ignore)
        let result5 = gate.update(frontmost: chrome, time: 0.5)
        #expect(result5.send == j)
        let result6 = gate.update(frontmost: chrome, time: 0.6)
        #expect(result6.send == nil)
    }

    @Test func cancelDiscardsWaitingKeys() {
        var gate = AppKeyGate()
        _ = gate.request(j, for: chrome, token: 1, frontmost: "com.apple.mail", time: 0)
        gate.cancel()
        #expect(!gate.isWaiting)
        let later = gate.update(frontmost: chrome, time: 0.5)
        #expect(later.send == nil && later.expired == nil)
    }

    @Test func aNewRequestIsPossibleAfterSendingOrGivingUp() {
        var gate = AppKeyGate()
        _ = gate.request(j, for: chrome, token: 1, frontmost: nil, time: 0)
        _ = gate.update(frontmost: nil, time: 5)
        let result7 = gate.request(l, for: chrome, token: 2, frontmost: chrome, time: 6)
        #expect(result7 == .send(l))
        let result8 = gate.request(j, for: chrome, token: 1, frontmost: nil, time: 7)
        #expect(result8 == .activate(bundleID: chrome))
    }

    /// Die Sperre wird beim Schicken frisch gefragt, nicht nur über ihre Meldung.
    @Test func nothingIsSentWhileLockedAndTheWaitingKeysAreGone() {
        var gate = AppKeyGate()
        _ = gate.request(j, for: chrome, token: 1, frontmost: nil, time: 0)
        let locked = gate.update(frontmost: chrome, time: 1, isLocked: true)
        #expect(locked.send == nil && locked.expired == nil)
        #expect(!gate.isWaiting)
        let unlocked = gate.update(frontmost: chrome, time: 1.5, isLocked: false)
        #expect(unlocked.send == nil && unlocked.expired == nil)
    }

    @Test func nothingIsSentAtOnceWhileLocked() {
        var gate = AppKeyGate()
        let decision = gate.request(j, for: chrome, token: 1, frontmost: chrome, time: 0, isLocked: true)
        #expect(decision == .ignore)
        #expect(!gate.isWaiting)
    }

    @Test func reportsWhetherTheActionHadToWait() {
        var gate = AppKeyGate()
        _ = gate.request(j, for: chrome, token: 1, frontmost: nil, time: 0)
        let arrived = gate.update(frontmost: chrome, time: 1)
        #expect(arrived.send == j)
        #expect(arrived.activated)
        let idle = gate.update(frontmost: chrome, time: 2)
        #expect(!idle.activated)
    }

    @Test func menuCommandsWaitLikeKeys() {
        let menu = TileAction.menu(MenuPath(names: ["Tab", "x"]))
        var gate = AppKeyGate()
        let decision = gate.request(menu, for: chrome, token: 1, frontmost: chrome, time: 0)
        #expect(decision == .send(menu))
    }
}
