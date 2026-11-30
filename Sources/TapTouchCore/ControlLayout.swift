import CoreGraphics

public enum MediaKey: CaseIterable, Sendable {
    case brightnessDown, brightnessUp, previous, playPause, next
}

/// Ein bedienbares Element der Steuerung.
public enum ControlElement: Hashable, Sendable {
    case mute
    case volume
    case media(MediaKey)
    /// 0..<15, zeilenweise.
    case tile(Int)
}

/// Wo was liegt: oben eine Zeile mit Reglern und Tasten, darunter das
/// Kachel-Raster. Einzige Quelle für Berührung und Zeichnung. Alle Maße als
/// Anteil der ganzen Oberfläche, Ursprung oben links.
public struct ControlLayout: Sendable {
    /// Die Steuerung: obere Zeile und 5 × 3 Kacheln.
    public static let standard = ControlLayout(isDash: false)
    /// Dash: nur Kacheln, 5 × 4 über die ganze Fläche oberhalb der Leiste.
    public static let dash = ControlLayout(isDash: true)
    public static let columns = 5
    public static let rows = 3
    public static var maxTiles: Int { columns * rows }
    /// So viele Kürzel fasst die Seite eines Programms: Ein Platz gehört der Zurück-Kachel.
    public static var maxPageShortcuts: Int { maxTiles - 1 }

    private static let topRow = (minY: 0.03, maxY: 0.20)
    private static let grid = CGRect(x: 0.02, y: 0.23, width: 0.96, height: 0.605)
    private static let columnGap = 0.015
    private static let rowGap = 0.02
    /// Die Strecke, über die die Mitte des Griffs läuft. Sie endet vor dem Rand der
    /// Regler-Fläche, damit Griff und Balken ganz auf dem Glas bleiben.
    public static let volumeTrack = (minX: 0.145, maxX: 0.485)

    private static let dashGrid = CGRect(x: 0.02, y: 0.03, width: 0.96, height: 0.805)
    private static let dashRows = 4

    private let isDash: Bool

    private init(isDash: Bool) {
        self.isDash = isDash
    }

    /// So viele Kacheln fasst das Raster.
    public var tileCapacity: Int { Self.columns * rowCount }

    private var rowCount: Int { isDash ? Self.dashRows : Self.rows }
    private var tileGrid: CGRect { isDash ? Self.dashGrid : Self.grid }

    /// Elemente, die es in diesem Raster nicht gibt, haben ein leeres Rechteck.
    public func frame(of element: ControlElement) -> CGRect {
        if isDash, !isTile(element) { return .zero }
        switch element {
        case .mute: return Self.inTopRow(0.02, 0.10)
        case .volume: return Self.inTopRow(0.11, 0.52)
        case .media(.brightnessDown): return Self.inTopRow(0.55, 0.63)
        case .media(.brightnessUp): return Self.inTopRow(0.64, 0.72)
        case .media(.previous): return Self.inTopRow(0.75, 0.82)
        case .media(.playPause): return Self.inTopRow(0.83, 0.90)
        case .media(.next): return Self.inTopRow(0.91, 0.98)
        case .tile(let index):
            let column = Double(index % Self.columns)
            let row = Double(index / Self.columns)
            let grid = tileGrid
            let width = (grid.width - Double(Self.columns - 1) * Self.columnGap) / Double(Self.columns)
            let height = (grid.height - Double(rowCount - 1) * Self.rowGap) / Double(rowCount)
            return CGRect(x: grid.minX + column * (width + Self.columnGap),
                          y: grid.minY + row * (height + Self.rowGap), width: width, height: height)
        }
    }

    /// `nil` in Zwischenräumen und außerhalb.
    public func element(atX x: Double, y: Double) -> ControlElement? {
        let point = CGPoint(x: x, y: y)
        let topRow: [ControlElement] = isDash ? [] : [.mute, .volume] + MediaKey.allCases.map(ControlElement.media)
        let candidates = topRow + (0..<tileCapacity).map(ControlElement.tile)
        return candidates.first { frame(of: $0).contains(point) }
    }

    /// Lautstärke 0…1 für diese x-Position, begrenzt.
    public func volume(atX x: Double) -> Double {
        let track = Self.volumeTrack
        return min(max((x - track.minX) / (track.maxX - track.minX), 0), 1)
    }

    private func isTile(_ element: ControlElement) -> Bool {
        if case .tile = element { return true }
        return false
    }

    private static func inTopRow(_ minX: Double, _ maxX: Double) -> CGRect {
        CGRect(x: minX, y: topRow.minY, width: maxX - minX, height: topRow.maxY - topRow.minY)
    }
}
