import CoreGraphics
import Testing
@testable import TapTouchCore

@Suite struct ControlLayoutTests {
    let layout = ControlLayout.standard
    var topRow: [ControlElement] { [.mute, .volume] + MediaKey.allCases.map(ControlElement.media) }
    var tiles: [ControlElement] { (0..<ControlLayout.maxTiles).map(ControlElement.tile) }

    @Test func everyElementHitsItself() {
        #expect(ControlLayout.maxTiles == 15)
        for element in topRow + tiles {
            let frame = layout.frame(of: element)
            #expect(layout.element(atX: frame.midX, y: frame.midY) == element)
        }
    }

    @Test func tilesAreEqualAndDoNotOverlap() {
        let frames = tiles.map(layout.frame(of:))
        for frame in frames {
            #expect(abs(frame.width - frames[0].width) < 1e-12 && abs(frame.height - frames[0].height) < 1e-12)
        }
        for (i, a) in frames.enumerated() {
            for b in frames[(i + 1)...] {
                #expect(a.intersection(b).isNull || a.intersection(b).width * a.intersection(b).height < 1e-12)
            }
        }
    }

    @Test func gapsBelongToNoElement() {
        let a = layout.frame(of: .tile(0)), b = layout.frame(of: .tile(1))
        #expect(layout.element(atX: (a.maxX + b.minX) / 2, y: a.midY) == nil)
        #expect(layout.element(atX: 0.5, y: 0.215) == nil)
        #expect(layout.element(atX: 0.5, y: 0.95) == nil)
        #expect(layout.element(atX: 0.535, y: 0.1) == nil)
    }

    @Test func tilesAreOrderedRowByRow() {
        let first = layout.frame(of: .tile(0)), last = layout.frame(of: .tile(4)), below = layout.frame(of: .tile(5))
        #expect(last.minX > first.maxX && abs(last.minY - first.minY) < 1e-12)
        #expect(below.minY > first.maxY && abs(below.minX - first.minX) < 1e-12)
    }

    @Test func volumeMapsLinearlyAndClamps() {
        let track = ControlLayout.volumeTrack
        #expect(layout.volume(atX: track.minX) == 0)
        #expect(abs(layout.volume(atX: (track.minX + track.maxX) / 2) - 0.5) < 1e-9)
        #expect(layout.volume(atX: track.maxX) == 1)
        #expect(layout.volume(atX: 0.0) == 0)
        #expect(layout.volume(atX: 0.9) == 1)
    }

    /// Der Griff ist bis zu 0,025 der Breite dick (halber Durchmesser); er und der Balken
    /// dürfen an beiden Enden nicht über die Glasfläche des Reglers hinausragen.
    @Test func volumeTrackLeavesRoomForTheKnobInsideItsFrame() {
        let frame = layout.frame(of: .volume)
        let track = ControlLayout.volumeTrack
        #expect(track.minX - frame.minX >= 0.034)
        #expect(frame.maxX - track.maxX >= 0.034)
    }

    @Test func everythingStaysAboveTheBar() {
        for element in topRow + tiles {
            #expect(layout.frame(of: element).maxY < 1 - SurfaceLayout.barHeight)
        }
    }

    // MARK: Dash

    let dash = ControlLayout.dash
    var dashTiles: [CGRect] { (0..<20).map { dash.frame(of: .tile($0)) } }

    @Test func dashHasTwentyTilesInFiveColumns() {
        #expect(dash.tileCapacity == 20)
        #expect(dashTiles[4].minX > dashTiles[3].maxX && abs(dashTiles[4].minY - dashTiles[0].minY) < 1e-12)
        #expect(dashTiles[5].minY > dashTiles[0].maxY && abs(dashTiles[5].minX - dashTiles[0].minX) < 1e-12)
        #expect(dashTiles[19].minY > dashTiles[14].maxY)
        for index in 0..<20 {
            let frame = dashTiles[index]
            #expect(dash.element(atX: frame.midX, y: frame.midY) == .tile(index))
        }
    }

    @Test func dashHasNoTopRow() {
        for element in topRow {
            let frame = layout.frame(of: element)
            let hit = dash.element(atX: frame.midX, y: frame.midY)
            if let hit, case .tile = hit {} else { #expect(hit == nil) }
        }
    }

    @Test func dashTilesStayAboveTheBarAndDoNotOverlap() {
        for (index, frame) in dashTiles.enumerated() {
            #expect(frame.minY >= 0.03 && frame.maxY < 1 - SurfaceLayout.barHeight)
            #expect(frame.minX >= 0.02 && frame.maxX <= 0.98 + 1e-12)
            for other in dashTiles[(index + 1)...] {
                #expect(!frame.intersects(other))
            }
        }
    }

    @Test func dashHasNothingBetweenTilesOrOutside() {
        let gapX = (dashTiles[0].maxX + dashTiles[1].minX) / 2
        #expect(dash.element(atX: gapX, y: dashTiles[0].midY) == nil)
        #expect(dash.element(atX: 0.5, y: 0.95) == nil)
    }

    @Test func standardLayoutIsUnchanged() {
        #expect(layout.tileCapacity == 15)
        let last = layout.frame(of: .tile(14))
        #expect(abs(last.maxX - 0.98) < 1e-9 && abs(last.maxY - 0.835) < 1e-9)
        #expect(layout.element(atX: 0.5, y: 0.1) == .volume)
    }
}
