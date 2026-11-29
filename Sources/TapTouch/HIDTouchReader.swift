import Foundation
import IOKit
import IOKit.hid
import TapTouchCore

/// Liest die Touch-Pakete des Tap über `IOHIDManager`. Läuft auf dem Main-RunLoop.
final class HIDTouchReader {
    var onContacts: (([TouchContact]) -> Void)?
    /// `true` = Tap da.
    var onConnectionChange: ((Bool) -> Void)?
    private(set) var isConnected = false
    /// Ergebnis des letzten `start()`.
    private(set) var openResult: IOReturn = kIOReturnNotOpen
    /// `true`, wenn das Gerät exklusiv geöffnet ist und macOS die Berührungen nicht selbst auswertet.
    private(set) var isSeized = false

    private let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    private var deviceCount = 0

    /// `kIOReturnNotPermitted` → fehlende Freigabe „Eingabeüberwachung“.
    @discardableResult
    func start() -> IOReturn {
        let match: [String: Any] = [
            kIOHIDVendorIDKey: DeviceIDs.touchVendorID,
            kIOHIDProductIDKey: DeviceIDs.touchProductID,
            kIOHIDDeviceUsagePageKey: DeviceIDs.touchUsagePage,
            kIOHIDDeviceUsageKey: DeviceIDs.touchUsage,
        ]
        IOHIDManagerSetDeviceMatching(manager, match as CFDictionary)
        let context = Unmanaged.passUnretained(self).toOpaque()

        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, _, _, _ in
            guard let context else { return }
            Unmanaged<HIDTouchReader>.fromOpaque(context).takeUnretainedValue().deviceChanged(by: 1)
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { context, _, _, _ in
            guard let context else { return }
            Unmanaged<HIDTouchReader>.fromOpaque(context).takeUnretainedValue().deviceChanged(by: -1)
        }, context)
        IOHIDManagerRegisterInputReportCallback(manager, { context, _, _, _, _, report, length in
            guard let context, length > 0 else { return }
            let bytes = Array(UnsafeBufferPointer(start: report, count: length))
            Unmanaged<HIDTouchReader>.fromOpaque(context).takeUnretainedValue().received(bytes)
        }, context)

        IOHIDManagerScheduleWithRunLoop(manager, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        // Exklusiv öffnen, damit macOS die Berührungen nicht zusätzlich selbst auswertet
        // (Versuch gegen den Zeiger, der beim Abheben verschwindet). Geht das nicht, normal öffnen.
        openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeSeizeDevice))
        isSeized = openResult == kIOReturnSuccess
        if !isSeized {
            openResult = IOHIDManagerOpen(manager, IOOptionBits(kIOHIDOptionsTypeNone))
        }
        NSLog("TapTouch: HID geöffnet, exklusiv=%@, Ergebnis=0x%08x", isSeized ? "ja" : "nein", openResult)
        return openResult
    }

    private func deviceChanged(by delta: Int) {
        deviceCount = max(0, deviceCount + delta)
        let connected = deviceCount > 0
        guard connected != isConnected else { return }
        isConnected = connected
        onConnectionChange?(connected)
    }

    private func received(_ bytes: [UInt8]) {
        guard let contacts = TouchReportParser.parse(bytes) else { return }
        onContacts?(contacts)
    }
}
