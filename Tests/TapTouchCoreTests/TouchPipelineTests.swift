import CoreGraphics
import Testing
@testable import TapTouchCore

final class FakeEnvironment: PointerEnvironment {
    var tapDisplayBounds: CGRect? = CGRect(x: -800, y: 0, width: 800, height: 500)
    var isPhysicalButtonDown = false
    var pointerLocation = CGPoint(x: 500, y: 300)
    var performed: [PointerEvent] = []
    func perform(_ event: PointerEvent) { performed.append(event) }
}

let centerClick: [PointerEvent] = [
    .buttonDown(.left, at: CGPoint(x: -400, y: 250), clickCount: 1),
    .buttonUp(.left, at: CGPoint(x: -400, y: 250), clickCount: 1),
]

@Suite struct TouchPipelineGatingTests {
    let env = FakeEnvironment()
    let pipeline: TouchPipeline

    init() {
        pipeline = TouchPipeline(environment: env)
        pipeline.returnsPointer = false
    }

    func tap(at time: Double) {
        pipeline.handle(contacts: [c(0, 0.5, 0.5)], time: time)
        pipeline.handle(contacts: [], time: time + 0.05)
    }

    @Test func tapBecomesClickInGlobalCoordinates() {
        tap(at: 0)
        #expect(env.performed == centerClick)
    }

    @Test func disabledPipelineDoesNothing() {
        pipeline.isEnabled = false
        tap(at: 0)
        #expect(env.performed == [])
    }

    @Test func noDisplayDoesNothing() {
        env.tapDisplayBounds = nil
        tap(at: 0)
        #expect(env.performed == [])
    }

    @Test func physicalButtonHeldIgnoresWholeTouch() {
        env.isPhysicalButtonDown = true
        pipeline.handle(contacts: [c(0, 0.5, 0.5)], time: 0)
        env.isPhysicalButtonDown = false
        pipeline.handle(contacts: [c(0, 0.5, 0.5)], time: 0.02)
        pipeline.handle(contacts: [], time: 0.05)
        #expect(env.performed == [])
    }

    @Test func touchAfterIgnoredTouchWorksAgain() {
        env.isPhysicalButtonDown = true
        tap(at: 0)
        env.isPhysicalButtonDown = false
        tap(at: 1)
        #expect(env.performed == centerClick)
    }

    @Test func displayVanishingMidTouchDropsTheTouch() {
        pipeline.handle(contacts: [c(0, 0.5, 0.5)], time: 0)
        env.tapDisplayBounds = nil
        pipeline.handle(contacts: [c(0, 0.5, 0.5)], time: 0.02)
        pipeline.handle(contacts: [], time: 0.05)
        #expect(env.performed == [])
    }

    @Test func disablingMidTouchDropsTheTouch() {
        pipeline.handle(contacts: [c(0, 0.5, 0.5)], time: 0)
        pipeline.isEnabled = false
        pipeline.isEnabled = true
        pipeline.handle(contacts: [c(0, 0.5, 0.5)], time: 0.02)
        pipeline.handle(contacts: [], time: 0.05)
        #expect(env.performed == [])
    }

    @Test func needsTicksUntilSequenceEnded() {
        #expect(pipeline.needsTicks == false)
        tap(at: 0)
        #expect(pipeline.needsTicks)
        pipeline.tick(time: 0.5)
        #expect(pipeline.needsTicks == false)
    }
}

@Suite struct TouchPipelinePointerReturnTests {
    let env = FakeEnvironment()
    let pipeline: TouchPipeline
    let home = CGPoint(x: 500, y: 300)

    init() {
        pipeline = TouchPipeline(environment: env)
    }

    func tap(at time: Double) {
        pipeline.handle(contacts: [c(0, 0.5, 0.5)], time: time)
        pipeline.handle(contacts: [], time: time + 0.05)
    }

    func drag(at time: Double) {
        pipeline.handle(contacts: [c(0, 0.25, 0.5)], time: time)
        pipeline.handle(contacts: [c(0, 0.5, 0.5)], time: time + 0.05)
    }

    var warps: [PointerEvent] {
        env.performed.filter { if case .warp = $0 { true } else { false } }
    }

    @Test func pointerReturnsAfterSequenceEnds() {
        tap(at: 0)
        #expect(warps == [])
        pipeline.tick(time: 0.5)
        #expect(env.performed == centerClick + [.warp(to: home)])
    }

    @Test func noReturnWhenPointerStartedOnTap() {
        env.pointerLocation = CGPoint(x: -10, y: 10)
        tap(at: 0)
        pipeline.tick(time: 0.5)
        #expect(env.performed == centerClick)
    }

    @Test func noReturnWhenOptionOff() {
        pipeline.returnsPointer = false
        tap(at: 0)
        pipeline.tick(time: 0.5)
        #expect(env.performed == centerClick)
    }

    @Test func noReturnBetweenTheTwoTapsOfADoubleTap() {
        tap(at: 0)
        env.pointerLocation = CGPoint(x: -400, y: 250)   // der Klick hat den Zeiger aufs Tap geholt
        pipeline.tick(time: 0.1)
        tap(at: 0.2)
        #expect(warps == [])
        pipeline.tick(time: 0.7)
        #expect(warps == [.warp(to: home)])
        #expect(env.performed.last == .warp(to: home))
    }

    @Test func dragAlsoReturns() {
        drag(at: 0)
        pipeline.handle(contacts: [], time: 0.1)
        pipeline.tick(time: 0.6)
        #expect(env.performed.last == .warp(to: home))
    }

    @Test func scrollAlsoReturns() {
        pipeline.handle(contacts: [c(0, 0.4, 0.5), c(1, 0.6, 0.5)], time: 0)
        pipeline.handle(contacts: [c(0, 0.4, 0.7), c(1, 0.6, 0.7)], time: 0.05)
        pipeline.handle(contacts: [], time: 0.1)
        pipeline.tick(time: 0.6)
        #expect(env.performed.last == .warp(to: home))
    }

    @Test func noReturnAfterCancel() {
        drag(at: 0)
        pipeline.cancel()
        pipeline.handle(contacts: [], time: 0.1)
        pipeline.tick(time: 0.6)
        #expect(warps == [])
    }

    @Test func cancelDuringDragPerformsButtonUp() {
        drag(at: 0)
        pipeline.cancel()
        #expect(env.performed.last == .buttonUp(.left, at: CGPoint(x: -400, y: 250), clickCount: 1))
    }

    @Test func displayVanishingDuringDragReleasesButton() {
        drag(at: 0)
        env.tapDisplayBounds = nil
        pipeline.handle(contacts: [c(0, 0.75, 0.5)], time: 0.1)
        #expect(env.performed.last == .buttonUp(.left, at: CGPoint(x: -400, y: 250), clickCount: 1))
        let count = env.performed.count
        pipeline.handle(contacts: [c(0, 0.9, 0.5)], time: 0.15)
        pipeline.handle(contacts: [], time: 0.2)
        pipeline.tick(time: 0.7)
        #expect(env.performed.count == count)
    }

    @Test func displayMovingDuringDragReleasesButton() {
        drag(at: 0)
        env.tapDisplayBounds = CGRect(x: 1728, y: 0, width: 800, height: 500)
        pipeline.handle(contacts: [c(0, 0.75, 0.5)], time: 0.1)
        #expect(env.performed.last == .buttonUp(.left, at: CGPoint(x: -400, y: 250), clickCount: 1))
    }
}

@Suite struct TouchPipelineReviewFixTests {
    let env = FakeEnvironment()
    let pipeline: TouchPipeline

    init() {
        pipeline = TouchPipeline(environment: env)
        pipeline.returnsPointer = false
    }

    var scrollDeltas: [CGVector] {
        env.performed.compactMap { if case .scroll(let delta, _) = $0 { delta } else { nil } }
    }

    /// Zwei Finger, deren Mittelpunkt bei y liegt.
    func two(_ y: Double) -> [TouchContact] { [c(0, 0.4, y), c(1, 0.6, y)] }

    @Test func slowScrollAccumulatesSubPixelMovement() {
        pipeline.handle(contacts: two(0.5), time: 0)
        pipeline.handle(contacts: two(0.54), time: 0.01)          // 20 px, startet das Scrollen
        for step in 1...4 {                                        // viermal 0,3 px
            pipeline.handle(contacts: two(0.54 + Double(step) * 0.0006), time: 0.01 + Double(step) * 0.01)
        }
        #expect(scrollDeltas == [CGVector(dx: 0, dy: 20), CGVector(dx: 0, dy: 1)])
    }

    @Test func scrollRemainderDoesNotLeakIntoTheNextTouch() {
        pipeline.handle(contacts: two(0.5), time: 0)
        pipeline.handle(contacts: two(0.5418), time: 0.01)         // 20,9 px → 20 gesendet, 0,9 Rest
        pipeline.handle(contacts: [], time: 0.02)
        pipeline.handle(contacts: two(0.5), time: 1)
        pipeline.handle(contacts: two(0.5404), time: 1.01)         // 20,2 px → 20, nicht 21
        #expect(scrollDeltas == [CGVector(dx: 0, dy: 20), CGVector(dx: 0, dy: 20)])
    }

    @Test func touchAfterDisconnectDuringDragWorks() {
        pipeline.handle(contacts: [c(0, 0.25, 0.5)], time: 0)
        pipeline.handle(contacts: [c(0, 0.5, 0.5)], time: 0.05)    // Ziehen läuft
        pipeline.deviceDisconnected()                               // kein „losgelassen“-Paket mehr
        #expect(env.performed.last == .buttonUp(.left, at: CGPoint(x: -400, y: 250), clickCount: 1))
        env.performed.removeAll()
        pipeline.handle(contacts: [c(0, 0.5, 0.5)], time: 5)
        pipeline.handle(contacts: [], time: 5.05)
        #expect(env.performed == centerClick)
    }
}
