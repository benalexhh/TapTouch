import AppKit
import ApplicationServices
import TapTouchCore

/// Sendet Medien- und Helligkeitstasten, wie sie die oberste Reihe einer Apple-Tastatur sendet.
enum MediaKeySender {
    static func send(_ key: MediaKey) {
        guard AXIsProcessTrusted() else { return }
        for isDown in [true, false] {
            // Aufbau wie bei den echten Tasten: Tastencode in den oberen Bits, darunter „gedrückt“ (0xA) oder „losgelassen“ (0xB).
            let state = isDown ? 0xA : 0xB
            let event = NSEvent.otherEvent(
                with: .systemDefined, location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state << 8)),
                timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                data1: (code(key) << 16) | (state << 8), data2: -1)
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    private static func code(_ key: MediaKey) -> Int {
        switch key {
        case .brightnessUp: 2
        case .brightnessDown: 3
        case .playPause: 16
        case .next: 17
        case .previous: 18
        }
    }
}
