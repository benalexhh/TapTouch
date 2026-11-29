/// Ein berührender Finger, normiert auf die Touch-Fläche.
public struct TouchContact: Equatable, Sendable {
    public let id: Int
    /// 0…1, links → rechts
    public let x: Double
    /// 0…1, oben → unten
    public let y: Double

    public init(id: Int, x: Double, y: Double) {
        self.id = id
        self.x = x
        self.y = y
    }
}

/// Liest das Eingabepaket des ILITEK-Controllers (Report-ID 4, 64 Byte).
///
/// Byte 0 Report-ID; ab Byte 1 zehn Blöcke à 5 Byte:
/// `[ID 6 Bit | berührt 1 Bit | frei 1 Bit]`, X u16 LE, Y u16 LE.
public enum TouchReportParser {
    static let reportID: UInt8 = 4
    static let minimumLength = 56
    static let slots = 10
    static let xMax = 16384.0
    static let yMax = 9600.0

    /// Nur berührende Finger. `nil`, wenn Report-ID ≠ 4 oder weniger als 56 Byte.
    public static func parse(_ bytes: [UInt8]) -> [TouchContact]? {
        guard bytes.count >= minimumLength, bytes[0] == reportID else { return nil }
        var contacts: [TouchContact] = []
        for slot in 0..<slots {
            let o = 1 + slot * 5
            let flags = bytes[o]
            guard flags & 0x40 != 0 else { continue }
            let rawX = Double(UInt16(bytes[o + 1]) | UInt16(bytes[o + 2]) << 8)
            let rawY = Double(UInt16(bytes[o + 3]) | UInt16(bytes[o + 4]) << 8)
            contacts.append(TouchContact(id: Int(flags & 0x3F),
                                         x: min(rawX, xMax) / xMax,
                                         y: min(rawY, yMax) / yMax))
        }
        return contacts
    }
}
