import AppKit
import CoreGraphics

/// Sucht den Bildschirm des Tap.
enum DisplayFinder {
    enum State: Equatable {
        case notFound
        case mirrored
        case found(CGRect)
    }

    /// Automatisch: Vendor 12775 + Model 4232, sonst Name „FLARE“.
    /// Die Auswahl von Hand zählt nur, wenn automatisch nichts gefunden wird.
    static func state(manualUUID: String?) -> State {
        guard let id = autoDetectedID() ?? manualUUID.flatMap(displayID(forUUID:)) else { return .notFound }
        if CGDisplayIsInMirrorSet(id) != 0 { return .mirrored }
        return .found(CGDisplayBounds(id))
    }

    /// `nil`, wenn nicht gefunden oder in einem Spiegel-Set.
    static func tapDisplayBounds(manualUUID: String?) -> CGRect? {
        if case .found(let bounds) = state(manualUUID: manualUUID) { return bounds }
        return nil
    }

    /// Alle aktiven Bildschirme außer dem Tap: Dort darf der Zeiger sein.
    static func pointerScreens(manualUUID: String?) -> [CGRect] {
        let tap = autoDetectedID() ?? manualUUID.flatMap(displayID(forUUID:))
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
        return ids.prefix(Int(count)).filter { $0 != tap }.map { CGDisplayBounds($0) }
    }

    static func autoDetected() -> Bool {
        autoDetectedID() != nil
    }

    static func externalDisplays() -> [(uuid: String, name: String)] {
        NSScreen.screens.compactMap { screen in
            guard let id = displayID(of: screen), CGDisplayIsBuiltin(id) == 0, let uuid = uuid(of: id) else { return nil }
            return (uuid, screen.localizedName)
        }
    }

    private static func autoDetectedID() -> CGDirectDisplayID? {
        let ids = onlineDisplays()
        if let id = ids.first(where: {
            CGDisplayVendorNumber($0) == DeviceIDs.displayVendor && CGDisplayModelNumber($0) == DeviceIDs.displayModel
        }) {
            return id
        }
        return NSScreen.screens.first { $0.localizedName == DeviceIDs.displayName }.flatMap(displayID(of:))
    }

    private static func onlineDisplays() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &ids, &count) == .success else { return [] }
        return Array(ids.prefix(Int(count)))
    }

    private static func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    private static func uuid(of id: CGDirectDisplayID) -> String? {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, uuid) as String?
    }

    private static func displayID(forUUID string: String) -> CGDirectDisplayID? {
        onlineDisplays().first { uuid(of: $0) == string }
    }
}
