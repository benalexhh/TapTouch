import CoreGraphics
import Testing
@testable import TapTouchCore

/// Ein Finger mitten auf diesem Element der Steuerung.
func on(_ element: ControlElement, id: Int = 0) -> TouchContact {
    let frame = ControlLayout.standard.frame(of: element)
    return TouchContact(id: id, x: frame.midX, y: frame.midY)
}

@Suite struct ControlStateTests {
    func tap(_ s: inout ControlState, _ element: ControlElement, at time: Double, lasting: Double = 0.1) -> [ControlEvent] {
        s.update(contacts: [on(element)], time: time) + s.update(contacts: [], time: time + lasting)
    }

    @Test func tileTapTriggersOnce() {
        var s = ControlState()
        #expect(tap(&s, .tile(3), at: 0) == [.tileTriggered(3)])
        #expect(s.update(contacts: [], time: 1) == [])
    }

    @Test func tileIsPressedWhileItCouldStillTrigger() {
        var s = ControlState()
        _ = s.update(contacts: [on(.tile(3))], time: 0)
        #expect(s.pressed == [.tile(3)])
        _ = s.update(contacts: [], time: 0.1)
        #expect(s.pressed.isEmpty)
    }

    @Test func slidingOffATileCancels() {
        var s = ControlState()
        _ = s.update(contacts: [on(.tile(0))], time: 0)
        _ = s.update(contacts: [on(.tile(1))], time: 0.05)
        #expect(s.pressed.isEmpty)
        #expect(s.update(contacts: [], time: 0.1) == [])
    }

    @Test func slidingOffAndBackStillTriggers() {
        var s = ControlState()
        _ = s.update(contacts: [on(.tile(0))], time: 0)
        _ = s.update(contacts: [on(.tile(1))], time: 0.05)
        _ = s.update(contacts: [on(.tile(0))], time: 0.1)
        #expect(s.update(contacts: [], time: 0.15) == [.tileTriggered(0)])
    }

    @Test func holdingATileTooLongDoesNotTrigger() {
        var s = ControlState()
        _ = s.update(contacts: [on(.tile(0))], time: 0)
        #expect(s.needsTicks)
        #expect(s.tick(time: 0.81) == [])
        #expect(s.pressed.isEmpty)
        #expect(s.needsTicks == false)
        #expect(s.update(contacts: [], time: 0.9) == [])
    }

    @Test func twoFingersOnTwoTilesTriggerNeither() {
        var s = ControlState()
        _ = s.update(contacts: [on(.tile(0), id: 0), on(.tile(1), id: 1)], time: 0)
        #expect(s.pressed.isEmpty)
        #expect(s.update(contacts: [], time: 0.1) == [])
    }

    @Test func secondTileFingerPoisonsEvenIfItLiftsFirst() {
        var s = ControlState()
        _ = s.update(contacts: [on(.tile(0), id: 0)], time: 0)
        _ = s.update(contacts: [on(.tile(0), id: 0), on(.tile(7), id: 1)], time: 0.05)
        #expect(s.update(contacts: [on(.tile(0), id: 0)], time: 0.1) == [])
        #expect(s.update(contacts: [], time: 0.15) == [])
    }

    @Test func tileBeyondTileCountDoesNotExist() {
        var s = ControlState()
        s.tileCount = 3
        #expect(tap(&s, .tile(7), at: 0) == [])
        #expect(tap(&s, .tile(2), at: 1) == [.tileTriggered(2)])
    }

    @Test func touchInAGapIsIgnored() {
        var s = ControlState()
        _ = s.update(contacts: [c(0, 0.5, 0.215)], time: 0)
        _ = s.update(contacts: [on(.tile(0))], time: 0.05)
        #expect(s.update(contacts: [], time: 0.1) == [])
    }

    @Test func volumeFollowsTheFinger() {
        var s = ControlState()
        #expect(s.update(contacts: [c(0, 0.13, 0.1)], time: 0) == [.volumeChanged(0)])
        let events = s.update(contacts: [c(0, 0.315, 0.1)], time: 0.05)
        #expect(events.count == 1)
        if case .volumeChanged(let value) = events.first { #expect(abs(value - 0.5) < 1e-9) } else { Issue.record("kein volumeChanged") }
        #expect(s.update(contacts: [c(0, 0.315, 0.1)], time: 0.1) == [])
        #expect(s.pressed == [.volume])
        #expect(s.update(contacts: [], time: 0.2) == [])
    }

    @Test func volumeKeepsFollowingOutsideItsFrame() {
        var s = ControlState()
        _ = s.update(contacts: [c(0, 0.2, 0.1)], time: 0)
        #expect(s.update(contacts: [c(0, 0.5, 0.6)], time: 0.05) == [.volumeChanged(1)])
    }

    @Test func volumeAndTileAreIndependent() {
        var s = ControlState()
        _ = s.update(contacts: [c(0, 0.2, 0.1)], time: 0)
        _ = s.update(contacts: [c(0, 0.2, 0.1), on(.tile(4), id: 1)], time: 0.1)
        #expect(s.update(contacts: [c(0, 0.2, 0.1)], time: 0.2) == [.tileTriggered(4)])
    }

    @Test func muteAndTransportTriggerOnLift() {
        var s = ControlState()
        #expect(s.update(contacts: [on(.mute)], time: 0) == [])
        #expect(s.update(contacts: [], time: 0.5) == [.muteToggled])
        #expect(tap(&s, .media(.playPause), at: 3) == [.mediaKey(.playPause)])
        #expect(tap(&s, .media(.previous), at: 4) == [.mediaKey(.previous)])
        #expect(tap(&s, .media(.next), at: 5) == [.mediaKey(.next)])
    }

    @Test func transportSlidingOffCancels() {
        var s = ControlState()
        _ = s.update(contacts: [on(.media(.next))], time: 0)
        _ = s.update(contacts: [on(.media(.playPause))], time: 0.05)
        #expect(s.update(contacts: [], time: 0.1) == [])
    }

    @Test func brightnessFiresOnTouchDownAndRepeats() {
        var s = ControlState()
        #expect(s.update(contacts: [on(.media(.brightnessUp))], time: 0) == [.mediaKey(.brightnessUp)])
        #expect(s.needsTicks)
        #expect(s.tick(time: 0.49) == [])
        #expect(s.tick(time: 0.5) == [.mediaKey(.brightnessUp)])
        #expect(s.tick(time: 0.6) == [])
        #expect(s.tick(time: 0.66) == [.mediaKey(.brightnessUp)])
    }

    @Test func brightnessRepeatStopsOnLift() {
        var s = ControlState()
        _ = s.update(contacts: [on(.media(.brightnessDown))], time: 0)
        #expect(s.update(contacts: [], time: 0.3) == [])
        #expect(s.tick(time: 1) == [])
        #expect(s.needsTicks == false)
    }

    @Test func cancelDiscardsEverythingSilently() {
        var s = ControlState()
        _ = s.update(contacts: [on(.tile(0), id: 0), on(.media(.brightnessUp), id: 1), c(2, 0.2, 0.1)], time: 0)
        s.cancel()
        #expect(s.pressed.isEmpty && s.needsTicks == false)
        #expect(s.tick(time: 1) == [])
        #expect(s.update(contacts: [on(.tile(0), id: 0), c(2, 0.4, 0.1)], time: 0.05) == [])
        #expect(s.update(contacts: [], time: 0.1) == [])
    }

    @Test func forgetFingersLetsTheSameIDTapAgain() {
        var s = ControlState()
        _ = s.update(contacts: [on(.tile(0))], time: 0)
        s.cancel()
        s.forgetFingers()
        #expect(tap(&s, .tile(1), at: 5) == [.tileTriggered(1)])
    }

    // MARK: Schutz der oberen Zeile vor der abgelegten Hand

    @Test func muteAndPlaybackDoNotTriggerAfterALongHold() {
        for element in [ControlElement.mute, .media(.playPause), .media(.next), .media(.previous)] {
            var s = ControlState()
            #expect(tap(&s, element, at: 0, lasting: 0.9) == [])
        }
    }

    @Test func muteIsNoLongerPressedAfterALongHold() {
        var s = ControlState()
        _ = s.update(contacts: [on(.mute)], time: 0)
        #expect(s.pressed == [.mute] && s.needsTicks)
        _ = s.tick(time: 0.9)
        #expect(s.pressed.isEmpty && !s.needsTicks)
    }

    /// Drei und mehr Finger zugleich sind eine Hand, kein gezielter Griff.
    @Test func topRowIgnoresFingersLandingAsPartOfAHand() {
        for element in [ControlElement.volume, .media(.brightnessUp), .mute, .media(.playPause)] {
            var s = ControlState()
            let hand = [c(1, 0.3, 0.9), c(2, 0.6, 0.9), on(element)]
            var events = s.update(contacts: hand, time: 0)
            events += s.tick(time: 0.6)
            events += s.update(contacts: [], time: 0.7)
            #expect(events == [])
            #expect(!s.needsTicks)
        }
    }

    @Test func topRowIgnoresAFingerJoiningTwoOthers() {
        var s = ControlState()
        _ = s.update(contacts: [c(1, 0.3, 0.9), c(2, 0.6, 0.9)], time: 0)
        let events = s.update(contacts: [c(1, 0.3, 0.9), c(2, 0.6, 0.9), on(.volume)], time: 0.1)
        #expect(events == [] && s.pressed.isEmpty)
    }

    @Test func topRowStillWorksNextToOneOtherFinger() {
        var s = ControlState()
        _ = s.update(contacts: [on(.volume)], time: 0)
        let events = s.update(contacts: [on(.volume), on(.media(.playPause), id: 1)], time: 0.1)
            + s.update(contacts: [on(.volume)], time: 0.2)
        #expect(events == [.mediaKey(.playPause)])
    }
}

/// Kacheln durch langes Halten abheben, ziehen und ablegen.
@Suite struct ControlStateReorderTests {
    /// Setzt einen Finger auf die Kachel und lässt die Haltezeit verstreichen.
    func lifted(_ index: Int, layout: ControlLayout = .standard, tileCount: Int? = nil) -> ControlState {
        var s = ControlState(layout: layout)
        if let tileCount { s.tileCount = tileCount }
        _ = s.update(contacts: [at(index, layout)], time: 0)
        _ = s.tick(time: 0.81)
        return s
    }

    func at(_ index: Int, _ layout: ControlLayout = .standard, id: Int = 0) -> TouchContact {
        let frame = layout.frame(of: .tile(index))
        return TouchContact(id: id, x: frame.midX, y: frame.midY)
    }

    @Test func tileLiftsAfterTheHoldTime() {
        let s = lifted(2)
        let finger = at(2)
        #expect(s.drag == TileDrag(from: 2, target: 2, x: finger.x, y: finger.y))
        #expect(s.pressed.isEmpty)
    }

    @Test func tileDoesNotLiftBeforeTheHoldTime() {
        var s = ControlState()
        _ = s.update(contacts: [at(2)], time: 0)
        _ = s.tick(time: 0.8)
        #expect(s.drag == nil)
        #expect(s.update(contacts: [], time: 0.8) == [.tileTriggered(2)])
    }

    @Test func liftAlsoHappensOnTheNextPacketWithoutTick() {
        var s = ControlState()
        _ = s.update(contacts: [at(2)], time: 0)
        #expect(s.update(contacts: [at(2)], time: 0.9) == [])
        #expect(s.drag?.from == 2)
    }

    @Test func liftedTileNeverTriggers() {
        var s = lifted(2)
        #expect(s.update(contacts: [], time: 1) == [])
        #expect(s.drag == nil)
    }

    @Test func draggingSetsTheNearestOccupiedSlotAsTarget() {
        var s = lifted(2)
        let finger = at(7)
        #expect(s.update(contacts: [finger], time: 1) == [])
        #expect(s.drag == TileDrag(from: 2, target: 7, x: finger.x, y: finger.y))
        // Knapp neben der Mitte von Kachel 8, noch in der Lücke: der nächste Platz zählt.
        let frame = ControlLayout.standard.frame(of: .tile(8))
        _ = s.update(contacts: [c(0, frame.minX - 0.004, frame.midY)], time: 1.1)
        #expect(s.drag?.target == 8)
    }

    @Test func droppingReportsTheMoveOnce() {
        var s = lifted(2)
        _ = s.update(contacts: [at(7)], time: 1)
        #expect(s.update(contacts: [], time: 1.1) == [.tileMoved(from: 2, to: 7)])
        #expect(s.drag == nil)
        #expect(s.update(contacts: [], time: 1.2) == [])
    }

    @Test func droppingOnTheOldSlotReportsNothing() {
        var s = lifted(2)
        _ = s.update(contacts: [at(7)], time: 1)
        _ = s.update(contacts: [at(2)], time: 1.1)
        #expect(s.update(contacts: [], time: 1.2) == [])
    }

    @Test func targetIsLimitedToExistingTiles() {
        var s = lifted(0, tileCount: 4)
        _ = s.update(contacts: [at(12)], time: 1)
        #expect(s.drag?.target == 3)
        #expect(s.update(contacts: [], time: 1.1) == [.tileMoved(from: 0, to: 3)])
    }

    @Test func farOutsideTheGridStillHasATarget() {
        var s = lifted(5, tileCount: 10)
        for (x, y) in [(0.5, 0.97), (0.3, 0.05), (-0.2, 1.4)] {
            _ = s.update(contacts: [c(0, x, y)], time: 1)
            #expect(s.drag.map { (0..<10).contains($0.target) } == true)
        }
        // Über der oberen Zeile, links: der nächste Platz ist Kachel 0 oder 1.
        _ = s.update(contacts: [c(0, 0.1, 0.05)], time: 1.2)
        #expect(s.drag?.target == 0)
    }

    @Test func singleTileCanOnlyStay() {
        var s = lifted(0, tileCount: 1)
        _ = s.update(contacts: [at(9)], time: 1)
        #expect(s.drag?.target == 0)
        #expect(s.update(contacts: [], time: 1.1) == [])
    }

    @Test func secondFingerBeforeLiftPreventsIt() {
        var s = ControlState()
        _ = s.update(contacts: [at(2)], time: 0)
        _ = s.update(contacts: [at(2), c(1, 0.5, 0.215)], time: 0.3)   // zweiter Finger in einer Lücke
        _ = s.update(contacts: [at(2)], time: 0.4)                     // und wieder weg
        _ = s.tick(time: 1)
        _ = s.update(contacts: [at(2)], time: 1.1)
        #expect(s.drag == nil)
        #expect(s.update(contacts: [], time: 1.2) == [])
    }

    @Test func otherFingersDownPreventLift() {
        var s = ControlState()
        _ = s.update(contacts: [at(2)], time: 0)
        _ = s.update(contacts: [at(2)], time: 0.3, otherFingersDown: true)
        _ = s.update(contacts: [at(2)], time: 0.4)
        _ = s.tick(time: 1)
        #expect(s.drag == nil)
    }

    @Test func fingerThatLeftTheTilePreventsLift() {
        var s = ControlState()
        _ = s.update(contacts: [at(2)], time: 0)
        _ = s.update(contacts: [at(3)], time: 0.2)
        _ = s.update(contacts: [at(2)], time: 0.4)
        _ = s.tick(time: 1)
        #expect(s.drag == nil)
    }

    @Test func secondFingerDuringDragCancels() {
        var s = lifted(2)
        _ = s.update(contacts: [at(7)], time: 1)
        #expect(s.update(contacts: [at(7), at(9, id: 1)], time: 1.1) == [])
        #expect(s.drag == nil)
        #expect(s.update(contacts: [], time: 1.2) == [])
        #expect(s.update(contacts: [at(4)], time: 2) + s.update(contacts: [], time: 2.1) == [.tileTriggered(4)])
    }

    @Test func otherFingersDownDuringDragCancel() {
        var s = lifted(2)
        _ = s.update(contacts: [at(7)], time: 1, otherFingersDown: true)
        #expect(s.drag == nil)
        #expect(s.update(contacts: [], time: 1.1) == [])
    }

    @Test func cancelDuringDragReportsNothing() {
        var s = lifted(2)
        _ = s.update(contacts: [at(7)], time: 1)
        s.cancel()
        #expect(s.drag == nil)
        #expect(s.update(contacts: [at(7)], time: 1.1) == [])
        #expect(s.update(contacts: [], time: 1.2) == [])
    }

    @Test func forgetFingersDuringDragClearsIt() {
        var s = lifted(2)
        s.forgetFingers()
        #expect(s.drag == nil)
        #expect(s.update(contacts: [], time: 1) == [])
    }

    @Test func liftIsDisabledWithoutPermission() {
        var s = ControlState()
        s.allowsReorder = false
        _ = s.update(contacts: [at(2)], time: 0)
        _ = s.tick(time: 1)
        _ = s.update(contacts: [at(2)], time: 1.1)
        #expect(s.drag == nil)
        #expect(s.update(contacts: [], time: 1.2) == [])
    }

    @Test func needsTicksUntilLiftedThenNot() {
        var s = ControlState()
        _ = s.update(contacts: [at(2)], time: 0)
        #expect(s.needsTicks)
        _ = s.tick(time: 0.81)
        #expect(s.drag != nil && !s.needsTicks)
    }

    @Test func topRowNeverLifts() {
        for element in [ControlElement.mute, .volume, .media(.playPause), .media(.brightnessUp)] {
            var s = ControlState()
            _ = s.update(contacts: [on(element)], time: 0)
            _ = s.tick(time: 1)
            _ = s.update(contacts: [on(element)], time: 1.1)
            #expect(s.drag == nil)
        }
    }

    @Test func tileBeyondCountDoesNotLift() {
        var s = ControlState()
        s.tileCount = 4
        _ = s.update(contacts: [at(9)], time: 0)
        _ = s.tick(time: 1)
        #expect(s.drag == nil)
    }

    @Test func dashLayoutLiftsAndMoves() {
        var s = lifted(19, layout: .dash)
        _ = s.update(contacts: [at(0, .dash)], time: 1)
        #expect(s.update(contacts: [], time: 1.1) == [.tileMoved(from: 19, to: 0)])
    }

    /// Auch wenn der andere Finger schon liegt, wenn der Kachel-Finger aufsetzt.
    @Test func otherFingersDownAtLandingPreventLift() {
        var s = ControlState()
        _ = s.update(contacts: [at(2)], time: 0, otherFingersDown: true)
        _ = s.tick(time: 0.81)
        #expect(s.drag == nil)
        _ = s.update(contacts: [at(2)], time: 1)
        #expect(s.drag == nil)
    }
}
