import Testing
@testable import TapTouchCore

@Suite struct TouchRouterTests {
    let pad = SurfaceLayout(mode: .touchpad)
    let screen = SurfaceLayout(mode: .screen)

    @Test func fingerOnContentGoesToContent() {
        var r = TouchRouter()
        #expect(r.route([c(0, 0.5, 0.5)], layout: pad) == RoutedTouches(content: [c(0, 0.5, 0.5)], chrome: [], outside: []))
    }

    @Test func fingerOnBarGoesToChromeWithOrigin() {
        var r = TouchRouter()
        let routed = r.route([c(0, 0.5, 0.95)], layout: pad)
        #expect(routed == RoutedTouches(content: [], chrome: [ChromeTouch(contact: c(0, 0.5, 0.95), origin: .tab(.keys))], outside: []))
    }

    @Test func fingerKeepsItsRegionWhileSliding() {
        var r = TouchRouter()
        _ = r.route([c(0, 0.5, 0.95)], layout: pad)
        let routed = r.route([c(0, 0.5, 0.3)], layout: pad)
        #expect(routed.content == [])
        #expect(routed.chrome == [ChromeTouch(contact: c(0, 0.5, 0.3), origin: .tab(.keys))])
    }

    @Test func contentFingerSlidingIntoBarStaysContent() {
        var r = TouchRouter()
        _ = r.route([c(0, 0.5, 0.5)], layout: pad)
        let routed = r.route([c(0, 0.5, 0.95)], layout: pad)
        #expect(routed.content == [c(0, 0.5, 0.95)])
        #expect(routed.chrome == [])
    }

    @Test func twoFingersOnDifferentRegions() {
        var r = TouchRouter()
        let routed = r.route([c(0, 0.5, 0.5), c(1, 0.1, 0.95)], layout: pad)
        #expect(routed.content == [c(0, 0.5, 0.5)])
        #expect(routed.chrome == [ChromeTouch(contact: c(1, 0.1, 0.95), origin: .tab(.touchpad))])
    }

    @Test func liftedIdIsForgottenAndReassigned() {
        var r = TouchRouter()
        _ = r.route([c(0, 0.5, 0.95)], layout: pad)
        _ = r.route([], layout: pad)
        #expect(r.route([c(0, 0.5, 0.5)], layout: pad).content == [c(0, 0.5, 0.5)])
    }

    @Test func discardedFingersVanishUntilLifted() {
        var r = TouchRouter()
        _ = r.route([c(0, 0.5, 0.5)], layout: pad)
        r.discardCurrentTouches()
        #expect(r.route([c(0, 0.6, 0.5)], layout: pad) == RoutedTouches(content: [], chrome: [], outside: []))
        #expect(r.route([c(0, 0.6, 0.5), c(1, 0.2, 0.2)], layout: pad).content == [c(1, 0.2, 0.2)])
        _ = r.route([], layout: pad)
        #expect(r.route([c(0, 0.6, 0.5)], layout: pad).content == [c(0, 0.6, 0.5)])
    }

    @Test func screenModeSplitsBackButtonAndOutside() {
        var r = TouchRouter()
        let routed = r.route([c(0, 0.97, 0.95), c(1, 0.5, 0.5)], layout: screen)
        #expect(routed.chrome == [ChromeTouch(contact: c(0, 0.97, 0.95), origin: .backButton)])
        #expect(routed.outside == [c(1, 0.5, 0.5)])
        #expect(routed.content == [])
    }

    @Test func discardedIDsVanishUntilLifted() {
        var r = TouchRouter()
        _ = r.route([c(0, 0.5, 0.5), c(1, 0.1, 0.95)], layout: pad)
        r.discard(ids: [1])
        let routed = r.route([c(0, 0.5, 0.5), c(1, 0.1, 0.95)], layout: pad)
        #expect(routed.content == [c(0, 0.5, 0.5)])
        #expect(routed.chrome == [])
        _ = r.route([c(0, 0.5, 0.5)], layout: pad)
        #expect(r.route([c(0, 0.5, 0.5), c(1, 0.1, 0.95)], layout: pad).chrome.count == 1)
    }

    @Test func resetForgetsEverything() {
        var r = TouchRouter()
        _ = r.route([c(0, 0.5, 0.95)], layout: pad)
        r.reset()
        #expect(r.route([c(0, 0.5, 0.5)], layout: pad).content == [c(0, 0.5, 0.5)])
    }
}

@Suite struct ChromeTapDetectorTests {
    let pad = SurfaceLayout(mode: .touchpad)
    func on(_ x: Double, _ y: Double = 0.95, origin: SurfaceRegion = .tab(.keys), id: Int = 0) -> ChromeTouch {
        ChromeTouch(contact: c(id, x, y), origin: origin)
    }

    @Test func tapOnTabIsReported() {
        var d = ChromeTapDetector()
        #expect(d.update([on(0.5)], layout: pad) == nil)
        #expect(d.pressed == .tab(.keys))
        #expect(d.update([], layout: pad) == .tab(.keys))
        #expect(d.pressed == nil)
    }

    @Test func slidingOffTheTabCancelsTheTap() {
        var d = ChromeTapDetector()
        _ = d.update([on(0.5)], layout: pad)
        #expect(d.update([on(0.9)], layout: pad) == nil)
        #expect(d.pressed == nil)
        #expect(d.update([], layout: pad) == nil)
    }

    @Test func slidingOffAndBackStillTaps() {
        var d = ChromeTapDetector()
        _ = d.update([on(0.5)], layout: pad)
        _ = d.update([on(0.5, 0.3)], layout: pad)
        _ = d.update([on(0.55)], layout: pad)
        #expect(d.pressed == .tab(.keys))
        #expect(d.update([], layout: pad) == .tab(.keys))
    }

    @Test func secondChromeFingerIsIgnored() {
        var d = ChromeTapDetector()
        _ = d.update([on(0.5)], layout: pad)
        _ = d.update([on(0.5), on(0.1, origin: .tab(.touchpad), id: 1)], layout: pad)
        #expect(d.update([on(0.1, origin: .tab(.touchpad), id: 1)], layout: pad) == .tab(.keys))
        #expect(d.update([], layout: pad) == nil)
    }

    @Test func nothingHappensWithoutTouches() {
        var d = ChromeTapDetector()
        #expect(d.update([], layout: pad) == nil)
    }
}
