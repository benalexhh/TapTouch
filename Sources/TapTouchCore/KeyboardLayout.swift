import CoreGraphics

public enum KeyModifier: CaseIterable, Sendable {
    case shift, control, option, command
    /// Die Feststelltaste rastet in der Tastatur selbst ein und wird jedem Tastendruck mitgegeben.
    case capsLock
}

public enum KeyRole: Equatable, Sendable {
    /// Die Beschriftung kommt aus der aktiven Tastaturbelegung.
    case character
    /// esc, Tab, Rückschritt, Eingabe, Leertaste, Pfeile: feste Beschriftung.
    case function
    case modifier(KeyModifier)
    case capsLock
}

/// Eine Taste, festgelegt über ihre Position auf einer echten Tastatur
/// (virtueller Tastencode), nicht über ihr Zeichen.
public struct KeyboardKey: Equatable, Sendable, Identifiable {
    /// Index in `KeyboardLayout.keys`.
    public let id: Int
    public let keyCode: UInt16
    public let role: KeyRole
    /// `nil` bei `.character`.
    public let fixedLabel: String?
    /// Anteil der ganzen Oberfläche, Ursprung oben links.
    public let frame: CGRect
}

/// Die Anordnung der Bildschirmtastatur: fünf Reihen wie bei einem MacBook
/// mit deutscher (ISO-)Tastatur. Einzige Quelle für Berührung und Zeichnung.
public struct KeyboardLayout: Sendable {
    public static let standard = KeyboardLayout()

    public let keys: [KeyboardKey]
    /// Die Glas-Fläche, auf der die Tasten liegen. Die Tasten kacheln sie ohne Lücke.
    public let trayFrame: CGRect

    private static let rows = 5.0
    /// Jede Reihe ist so viele Einheiten breit; eine Buchstabentaste ist eine Einheit.
    private static let unitsPerRow = 15.5

    private init() {
        let tray = CGRect(x: 0.02, y: 0.03, width: 0.96, height: 1 - SurfaceLayout.barHeight - 0.05)
        let unit = tray.width / Self.unitsPerRow
        let rowHeight = tray.height / Self.rows
        var keys: [KeyboardKey] = []

        /// `row` und `rowSpan` in Reihen, `start` und `width` in Einheiten.
        func add(_ code: UInt16, _ role: KeyRole, _ label: String?, row: Double, start: Double, width: Double,
                 rowSpan: Double = 1) {
            let frame = CGRect(x: tray.minX + start * unit, y: tray.minY + row * rowHeight,
                               width: width * unit, height: rowSpan * rowHeight)
            keys.append(KeyboardKey(id: keys.count, keyCode: code, role: role, fixedLabel: label, frame: frame))
        }

        /// Legt Tasten nebeneinander in eine Reihe und liefert die erreichte Breite.
        func layOut(row: Double, _ entries: [(code: UInt16, role: KeyRole, label: String?, width: Double)]) -> Double {
            var x = 0.0
            for entry in entries {
                add(entry.code, entry.role, entry.label, row: row, start: x, width: entry.width)
                x += entry.width
            }
            return x
        }
        func chars(_ codes: [UInt16]) -> [(code: UInt16, role: KeyRole, label: String?, width: Double)] {
            codes.map { ($0, .character, nil, 1) }
        }

        // Reihe 1: esc ^ 1 … 0 ß ´ ⌫
        _ = layOut(row: 0, [(53, .function, "esc", 1)]
            + chars([10, 18, 19, 20, 21, 23, 22, 26, 28, 25, 29, 27, 24])
            + [(51, .function, "⌫", 1.5)])

        // Reihe 2: ⇥ q w e r t z u i o p ü +
        let returnStart = layOut(row: 1, [(48, .function, "⇥", 1.5)]
            + chars([12, 13, 14, 15, 17, 16, 32, 34, 31, 35, 33])
            + [(30, .character, nil, 1.25)])

        // Reihe 3: ⇪ a s d f g h j k l ö ä #
        _ = layOut(row: 2, [(57, .capsLock, "⇪", 1.75)]
            + chars([0, 1, 2, 3, 5, 4, 38, 40, 37, 41, 39, 42]))

        // Eingabetaste: hoch wie auf einer ISO-Tastatur, über Reihe 2 und 3.
        add(36, .function, "⏎", row: 1, start: returnStart, width: Self.unitsPerRow - returnStart, rowSpan: 2)

        // Reihe 4: ⇧ < y x c v b n m , . - ⇧
        _ = layOut(row: 3, [(56, .modifier(.shift), "⇧", 1.25)]
            + chars([50, 6, 7, 8, 9, 11, 45, 46, 43, 47, 44])
            + [(60, .modifier(.shift), "⇧", 3.25)])

        // Reihe 5: ctrl ⌥ ⌘ Leertaste ⌘ ⌥ ← ↑↓ →
        let arrowsStart = layOut(row: 4, [
            (59, .modifier(.control), "ctrl", 1.25),
            (58, .modifier(.option), "⌥", 1.25),
            (55, .modifier(.command), "⌘", 1.5),
            (49, .function, "", 5.75),
            (54, .modifier(.command), "⌘", 1.5),
            (61, .modifier(.option), "⌥", 1.25),
            (123, .function, "←", 1),
        ])
        // ↑ und ↓ teilen sich eine Tastenbreite, übereinander.
        add(126, .function, "↑", row: 4, start: arrowsStart, width: 1, rowSpan: 0.5)
        add(125, .function, "↓", row: 4.5, start: arrowsStart, width: 1, rowSpan: 0.5)
        add(124, .function, "→", row: 4, start: arrowsStart + 1, width: Self.unitsPerRow - arrowsStart - 1)

        self.keys = keys
        self.trayFrame = tray
    }

    /// `nil` außerhalb von `trayFrame`.
    public func key(atX x: Double, y: Double) -> KeyboardKey? {
        let point = CGPoint(x: x, y: y)
        guard trayFrame.contains(point) else { return nil }
        if let hit = keys.first(where: { $0.frame.contains(point) }) { return hit }
        // Rundung kann zwischen zwei Tasten eine Lücke von einem Bit lassen: nächste Taste nehmen.
        return keys.min { distance(from: point, to: $0.frame) < distance(from: point, to: $1.frame) }
    }

    private func distance(from point: CGPoint, to rect: CGRect) -> Double {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return Double(dx * dx + dy * dy)
    }
}
