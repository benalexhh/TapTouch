import CoreGraphics

/// Rechnet normierte Touch-Koordinaten auf einen Bildschirm um.
public struct DisplayMapper: Equatable, Sendable {
    /// Globale Koordinaten, Ursprung oben links (wie `CGDisplayBounds`).
    public let bounds: CGRect

    public init(bounds: CGRect) {
        self.bounds = bounds
    }

    /// Ergebnis liegt immer in `[minX, maxX-1] × [minY, maxY-1]`.
    public func point(x: Double, y: Double) -> CGPoint {
        let px = bounds.minX + x * bounds.width
        let py = bounds.minY + y * bounds.height
        return CGPoint(x: min(max(px, bounds.minX), bounds.maxX - 1),
                       y: min(max(py, bounds.minY), bounds.maxY - 1))
    }

    /// Normierte Strecke → Punkte (für Scroll-Deltas), ohne Begrenzung.
    public func delta(dx: Double, dy: Double) -> CGVector {
        CGVector(dx: dx * bounds.width, dy: dy * bounds.height)
    }
}
