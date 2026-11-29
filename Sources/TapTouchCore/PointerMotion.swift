import CoreGraphics
import Foundation

/// Finger-Bewegung → Zeiger-Bewegung: langsam fein, schnell weit.
public struct PointerAcceleration: Sendable {
    /// Touch-Fläche in mm.
    public var padSize = CGSize(width: 217, height: 136)
    /// mm/s: bis hier `minGain`.
    public var slowSpeed = 30.0
    /// mm/s: ab hier `maxGain`.
    public var fastSpeed = 300.0
    /// Punkte je mm.
    public var minGain = 2.5
    public var maxGain = 8.0
    /// Sekunden; längere Pausen zwischen Paketen zählen als so lang.
    public var maxInterval = 0.1

    public init() {}

    /// Normierte Finger-Bewegung seit dem letzten Paket → Zeiger-Bewegung in Punkten.
    public func pointerDelta(dx: Double, dy: Double, dt: TimeInterval) -> CGVector {
        let mmX = dx * padSize.width
        let mmY = dy * padSize.height
        let distance = (mmX * mmX + mmY * mmY).squareRoot()
        guard distance > 0 else { return .zero }

        let gain: Double
        if dt > 0 {
            let speed = distance / min(dt, maxInterval)
            let t = min(max((speed - slowSpeed) / (fastSpeed - slowSpeed), 0), 1)
            gain = minGain + (maxGain - minGain) * t
        } else {
            gain = minGain
        }
        return CGVector(dx: mmX * gain, dy: mmY * gain)
    }
}

public enum PointerConfinement {
    /// Der Zeiger kommt von `origin` und trifft auf das Tap. Liegt in seiner Richtung dahinter
    /// ein erlaubter Bildschirm, ist das Ergebnis der Punkt dort; sonst `nil`.
    public static func passThrough(from origin: CGPoint, across tap: CGRect, to screens: [CGRect]) -> CGPoint? {
        let exit: CGPoint
        if origin.x < tap.minX {
            exit = CGPoint(x: tap.maxX, y: origin.y)
        } else if origin.x >= tap.maxX {
            exit = CGPoint(x: tap.minX - 1, y: origin.y)
        } else if origin.y < tap.minY {
            exit = CGPoint(x: origin.x, y: tap.maxY)
        } else if origin.y >= tap.maxY {
            exit = CGPoint(x: origin.x, y: tap.minY - 1)
        } else {
            return nil
        }
        return screens.contains { $0.contains(exit) } ? exit : nil
    }

    /// Ziel = `location + delta`, begrenzt auf die erlaubten Bildschirme.
    /// Ohne Bildschirme: `location`.
    public static func move(from location: CGPoint, by delta: CGVector, within screens: [CGRect],
                            avoiding tap: CGRect? = nil) -> CGPoint {
        let target = CGPoint(x: location.x + delta.dx, y: location.y + delta.dy)
        // Liegt das Tap zwischen zwei Bildschirmen, springt der Zeiger darüber hinweg,
        // statt an seiner Kante gefangen zu sein.
        if let tap, tap.contains(target), !tap.contains(location),
           let beyond = passThrough(from: location, across: tap, to: screens) {
            return beyond
        }
        var best: (point: CGPoint, distance: Double, containsStart: Bool)?
        for screen in screens where screen.width >= 1 && screen.height >= 1 {
            let point = CGPoint(x: min(max(target.x, screen.minX), screen.maxX - 1),
                                y: min(max(target.y, screen.minY), screen.maxY - 1))
            let dx = Double(point.x - target.x)
            let dy = Double(point.y - target.y)
            let distance = (dx * dx + dy * dy).squareRoot()
            let containsStart = screen.contains(location)
            if let current = best {
                let closer = distance < current.distance
                let tieBreak = distance == current.distance && containsStart && !current.containsStart
                if closer || tieBreak { best = (point, distance, containsStart) }
            } else {
                best = (point, distance, containsStart)
            }
        }
        return best?.point ?? location
    }
}
