/// Die einzige Stelle mit Geräte- und Bildschirm-Kennungen.
enum DeviceIDs {
    /// ILITEK-TP, der Touch-Controller im Logitech Tap.
    static let touchVendorID = 0x222A
    static let touchProductID = 0x0001
    /// HID-Touchscreen: Usage Page „Digitizer“, Usage „Touch Screen“.
    static let touchUsagePage = 0x0D
    static let touchUsage = 0x04

    /// So meldet sich der Tap-Bildschirm über DisplayLink.
    static let displayVendor: UInt32 = 12775
    static let displayModel: UInt32 = 4232
    static let displayName = "FLARE"
}
