import CoreGraphics
import Testing
@testable import TapTouchCore

@Suite struct SurfaceLayoutTests {
    let pad = SurfaceLayout(mode: .touchpad)
    let screen = SurfaceLayout(mode: .screen)

    @Test func contentAboveBar() {
        #expect(pad.region(atX: 0.5, y: 0.5) == .content)
        #expect(pad.region(atX: 0.5, y: 0.85) == .content)
    }

    @Test func barSplitsIntoFiveTabs() {
        #expect(pad.region(atX: 0.1, y: 0.95) == .tab(.touchpad))
        #expect(pad.region(atX: 0.3, y: 0.95) == .tab(.keyboard))
        #expect(pad.region(atX: 0.5, y: 0.95) == .tab(.keys))
        #expect(pad.region(atX: 0.7, y: 0.95) == .tab(.dashboards))
        #expect(pad.region(atX: 0.9, y: 0.95) == .tab(.screen))
    }

    @Test func tabBoundaries() {
        #expect(pad.region(atX: 0.2, y: 0.95) == .tab(.touchpad))     // Grenze liegt jetzt bei 0.218
        #expect(pad.region(atX: 0.22, y: 0.95) == .tab(.keyboard))
        #expect(pad.region(atX: 1.0, y: 0.95) == .tab(.screen))
        #expect(pad.region(atX: 0.5, y: 1 - SurfaceLayout.barHeight) == .tab(.keys))
    }

    @Test func outOfRangeIsClamped() {
        #expect(pad.region(atX: -1, y: 2) == .tab(.touchpad))
        #expect(pad.region(atX: 3, y: -1) == .content)
    }

    @Test func screenModeHasOnlyBackButton() {
        #expect(screen.region(atX: 0.97, y: 0.95) == .backButton)
        #expect(screen.region(atX: 0.5, y: 0.95) == nil)
        #expect(screen.region(atX: 0.5, y: 0.5) == nil)
    }

    func close(_ a: CGRect?, _ b: CGRect) -> Bool {
        guard let a else { return false }
        return abs(a.minX - b.minX) < 1e-12 && abs(a.minY - b.minY) < 1e-12
            && abs(a.width - b.width) < 1e-12 && abs(a.height - b.height) < 1e-12
    }

    var capsule: CGRect {
        CGRect(x: 0.03, y: 1 - SurfaceLayout.barHeight + 0.012, width: 0.94, height: SurfaceLayout.barHeight - 0.042)
    }

    @Test func capsuleFrameSitsInsideTheBar() {
        #expect(close(pad.capsuleFrame, capsule))
    }

    @Test func capsuleIsMissingInScreenMode() {
        #expect(screen.capsuleFrame == nil)
    }

    @Test func tabFramesAreFiveEqualSegmentsOfTheCapsule() {
        for (index, tab) in SurfaceMode.allCases.enumerated() {
            let expected = CGRect(x: 0.03 + Double(index) * 0.188, y: capsule.minY, width: 0.188, height: capsule.height)
            #expect(close(pad.frame(of: .tab(tab)), expected))
        }
    }

    @Test func tapBesideTheCapsuleCountsForTheNearestTab() {
        #expect(pad.region(atX: 0.0, y: 0.95) == .tab(.touchpad))
        #expect(pad.region(atX: 0.999, y: 0.95) == .tab(.screen))
        #expect(pad.region(atX: 0.5, y: 0.999) == .tab(.keys))
        #expect(pad.region(atX: 0.5, y: 1 - SurfaceLayout.barHeight + 0.001) == .tab(.keys))
    }

    @Test func framesMatchRegions() {
        #expect(close(pad.frame(of: .tab(.keys)), CGRect(x: 0.406, y: capsule.minY, width: 0.188, height: capsule.height)))
        #expect(pad.frame(of: .content) == CGRect(x: 0, y: 0, width: 1, height: 1 - SurfaceLayout.barHeight))
        #expect(pad.frame(of: .backButton) == nil)
        #expect(screen.frame(of: .backButton) == CGRect(x: 1 - 0.07, y: 1 - 0.11, width: 0.07, height: 0.11))
        #expect(screen.frame(of: .content) == nil)
    }

    /// Was man sieht und was auf Berührung reagiert, liegt deckungsgleich.
    @Test func everyTabFrameHitsItsOwnTab() {
        for tab in SurfaceMode.allCases {
            guard let frame = pad.frame(of: .tab(tab)) else {
                Issue.record("kein Rechteck für \(tab)")
                continue
            }
            #expect(pad.region(atX: frame.midX, y: frame.midY) == .tab(tab))
            #expect(pad.region(atX: frame.minX + 0.001, y: frame.minY + 0.001) == .tab(tab))
            #expect(pad.region(atX: frame.maxX - 0.001, y: frame.maxY - 0.001) == .tab(tab))
        }
    }

    @Test func keyboardModeBarIsOnlyTheCapsule() {
        let keyboard = SurfaceLayout(mode: .keyboard)
        #expect(keyboard.region(atX: 0.5, y: 0.95) == .tab(.keys))
        #expect(keyboard.region(atX: 0.005, y: 0.95) == .content)
        #expect(keyboard.region(atX: 0.5, y: 0.999) == .content)
        #expect(keyboard.region(atX: 0.5, y: 1 - SurfaceLayout.barHeight + 0.001) == .content)
    }

    @Test func otherModesKeepTheGenerousBar() {
        #expect(pad.region(atX: 0.005, y: 0.95) == .tab(.touchpad))
        #expect(SurfaceLayout(mode: .keys).region(atX: 0.5, y: 0.999) == .tab(.keys))
    }

    @Test func titles() {
        #expect(SurfaceMode.allCases.map(\.title) == ["Touchpad", "Tastatur", "Steuerung", "Kurzbefehle", "Desktop"])
    }
}
