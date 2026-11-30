import Testing
@testable import TapTouchCore

@Suite struct AppStatusTests {
    func resolve(denied: Bool = false, connected: Bool = true, display: TapDisplayAvailability = .found,
                 trusted: Bool = true, enabled: Bool = true) -> AppStatus {
        AppStatus.resolve(inputMonitoringDenied: denied, tapConnected: connected, display: display,
                          accessibilityTrusted: trusted, enabled: enabled)
    }

    @Test func allGoodIsActive() { #expect(resolve() == .active) }
    @Test func deniedInputMonitoringWinsOverEverything() {
        #expect(resolve(denied: true, connected: false, display: .notFound, trusted: false) == .inputMonitoringMissing)
    }
    @Test func disconnectedTapComesBeforeDisplay() {
        #expect(resolve(connected: false, display: .notFound) == .tapDisconnected)
    }
    @Test func displayNotFound() { #expect(resolve(display: .notFound, trusted: false) == .displayNotFound) }
    @Test func displayMirrored() { #expect(resolve(display: .mirrored) == .displayMirrored) }
    @Test func missingAccessibility() { #expect(resolve(trusted: false, enabled: false) == .accessibilityMissing) }
    @Test func switchedOff() { #expect(resolve(enabled: false) == .disabled) }
}
