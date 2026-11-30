import CoreGraphics

/// Die Ansichten der Oberfläche, in der Reihenfolge der Leiste.
public enum SurfaceMode: String, CaseIterable, Sendable {
    case touchpad, keyboard, keys, dashboards, screen

    public var title: String {
        switch self {
        case .touchpad: "Touchpad"
        case .keyboard: "Tastatur"
        case .keys: "Steuerung"
        case .dashboards: "Kurzbefehle"
        case .screen: "Desktop"
        }
    }
}

public enum SurfaceRegion: Equatable, Sendable {
    /// Inhalt der Ansicht (Touchpad-Fläche, Platzhalter).
    case content
    case tab(SurfaceMode)
    /// Nur in `.screen`: führt zurück zur Oberfläche.
    case backButton
}

/// Wo welche Fläche liegt. Alle Maße als Anteil (0…1), Ursprung oben links.
public struct SurfaceLayout: Equatable, Sendable {
    public static let barHeight = 1.0 / 7.0
    /// ≈ 1,5 cm von 217 mm
    public static let backButtonWidth = 0.07
    /// ≈ 1,5 cm von 136 mm
    public static let backButtonHeight = 0.11
    /// Die sichtbare Leiste ist eine Kapsel mit Abstand zum Rand.
    public static let capsuleInsetX = 0.03
    /// Abstand unter der Oberkante der Leiste.
    public static let capsuleInsetTop = 0.012
    /// Abstand zum unteren Bildschirmrand.
    public static let capsuleInsetBottom = 0.03

    public let mode: SurfaceMode

    public init(mode: SurfaceMode) {
        self.mode = mode
    }

    /// `nil`: gehört nicht zur Oberfläche (nur in `.screen` möglich).
    public func region(atX x: Double, y: Double) -> SurfaceRegion? {
        let x = min(max(x, 0), 1)
        let y = min(max(y, 0), 1)
        if mode == .screen {
            let onButton = x >= 1 - Self.backButtonWidth && y >= 1 - Self.backButtonHeight
            return onButton ? .backButton : nil
        }
        guard y >= 1 - Self.barHeight else { return .content }
        // In der Tastatur-Ansicht liegt die Leiste direkt unter der Leertaste. Dort zählt
        // nur die sichtbare Kapsel als Leiste, damit ein zu tief gelandeter Daumen nicht
        // die Ansicht wechselt.
        if mode == .keyboard, let capsule = capsuleFrame, !capsule.contains(CGPoint(x: x, y: y)) {
            return .content
        }
        // Das untere Siebtel ist als Ganzes Leiste: Ein Tipp neben die Kapsel
        // zählt für das nächstliegende Segment.
        let tabs = SurfaceMode.allCases
        let inside = min(max(x, Self.capsuleInsetX), 1 - Self.capsuleInsetX) - Self.capsuleInsetX
        let index = min(Int(inside / Self.segmentWidth), tabs.count - 1)
        return .tab(tabs[index])
    }

    /// Die sichtbare Kapsel; `nil` in `.screen`.
    public var capsuleFrame: CGRect? {
        guard mode != .screen else { return nil }
        return CGRect(x: Self.capsuleInsetX,
                      y: 1 - Self.barHeight + Self.capsuleInsetTop,
                      width: 1 - 2 * Self.capsuleInsetX,
                      height: Self.barHeight - Self.capsuleInsetTop - Self.capsuleInsetBottom)
    }

    private static var segmentWidth: Double {
        (1 - 2 * capsuleInsetX) / Double(SurfaceMode.allCases.count)
    }

    /// Normiertes Rechteck zum Zeichnen; `nil`, wenn die Fläche in dieser Ansicht fehlt.
    public func frame(of region: SurfaceRegion) -> CGRect? {
        switch (region, mode == .screen) {
        case (.backButton, true):
            return CGRect(x: 1 - Self.backButtonWidth, y: 1 - Self.backButtonHeight,
                          width: Self.backButtonWidth, height: Self.backButtonHeight)
        case (.content, false):
            return CGRect(x: 0, y: 0, width: 1, height: 1 - Self.barHeight)
        case (.tab(let tab), false):
            guard let index = SurfaceMode.allCases.firstIndex(of: tab), let capsule = capsuleFrame else { return nil }
            return CGRect(x: capsule.minX + Double(index) * Self.segmentWidth, y: capsule.minY,
                          width: Self.segmentWidth, height: capsule.height)
        default:
            return nil
        }
    }
}
