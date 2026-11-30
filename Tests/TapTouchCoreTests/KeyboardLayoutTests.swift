import CoreGraphics
import Testing
@testable import TapTouchCore

@Suite struct KeyboardLayoutTests {
    let layout = KeyboardLayout.standard

    func key(_ code: UInt16) -> KeyboardKey {
        layout.keys.first { $0.keyCode == code }!
    }

    @Test func hasSixtyFiveKeysWithUniqueIDs() {
        #expect(layout.keys.count == 65)
        #expect(layout.keys.map(\.id) == Array(0..<65))
    }

    @Test func everyKeyHitsItself() {
        for k in layout.keys {
            #expect(layout.key(atX: k.frame.midX, y: k.frame.midY) == k)
        }
    }

    @Test func keysTileTheTrayWithoutGapOrOverlap() {
        let area = layout.keys.reduce(0.0) { $0 + Double($1.frame.width * $1.frame.height) }
        #expect(abs(area - Double(layout.trayFrame.width * layout.trayFrame.height)) < 1e-9)
        for a in layout.keys {
            for b in layout.keys where a.id < b.id {
                let overlap = a.frame.intersection(b.frame)
                #expect(overlap.isNull || Double(overlap.width * overlap.height) < 1e-12)
            }
        }
    }

    @Test func everyPointOfTheTrayBelongsToAKey() {
        let t = layout.trayFrame
        for ix in 0..<40 {
            for iy in 0..<10 {
                let x = t.minX + t.width * (Double(ix) + 0.5) / 40
                let y = t.minY + t.height * (Double(iy) + 0.5) / 10
                #expect(layout.key(atX: x, y: y) != nil)
            }
        }
    }

    @Test func outsideTheTrayIsNoKey() {
        #expect(layout.key(atX: 0.5, y: 0.95) == nil)
        #expect(layout.key(atX: 0.005, y: 0.5) == nil)
    }

    @Test func knownPositions() {
        let space = key(49)
        #expect(layout.keys.allSatisfy { $0.frame.width <= space.frame.width })
        let rowHeight = layout.trayFrame.height / 5
        #expect(abs(key(36).frame.height - 2 * rowHeight) < 1e-12)
        #expect(abs(key(12).frame.height - rowHeight) < 1e-12)
        #expect(abs(key(126).frame.minX - key(125).frame.minX) < 1e-12)
        #expect(key(126).frame.maxY <= key(125).frame.minY + 1e-12)
        #expect(key(53).frame.minX == layout.trayFrame.minX)          // esc ganz links oben
        #expect(key(10).frame.minX > key(53).frame.minX && key(10).frame.minX < key(18).frame.minX)   // ^ zwischen esc und 1
    }

    @Test func rolesAndLabels() {
        #expect(key(56).role == .modifier(.shift) && key(60).role == .modifier(.shift))
        #expect(key(55).role == .modifier(.command) && key(54).role == .modifier(.command))
        #expect(key(58).role == .modifier(.option) && key(61).role == .modifier(.option))
        #expect(key(59).role == .modifier(.control))
        #expect(key(57).role == .capsLock)
        #expect(key(12).role == .character && key(12).fixedLabel == nil)
        #expect(key(51).role == .function && key(51).fixedLabel == "⌫")
        #expect(key(49).fixedLabel == "")
        #expect(key(36).fixedLabel == "⏎" && key(53).fixedLabel == "esc" && key(59).fixedLabel == "ctrl")
    }

    @Test func trayStaysAboveTheBar() {
        #expect(layout.trayFrame.maxY < 1 - SurfaceLayout.barHeight)
    }

    @Test func arrowKeysAreAsWideAsLetterKeys() {
        let layout = KeyboardLayout.standard
        func width(_ code: UInt16) -> Double { Double(layout.keys.first { $0.keyCode == code }!.frame.width) }
        let letter = width(0)
        for arrow: UInt16 in [123, 124, 125, 126] {
            #expect(abs(width(arrow) - letter) < 1e-9, "\(arrow)")
        }
    }
}
