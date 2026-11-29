import ApplicationServices
import Carbon
import CoreGraphics
import TapTouchCore

/// Schickt Tasten-Ereignisse der Bildschirmtastatur als echte Tastendrücke ins System.
enum KeySender {
    private static let source = CGEventSource(stateID: .privateState)
    private static var planner = KeyPostPlanner()

    static func post(_ event: KeyEvent) {
        // Der Plan läuft auch ohne Freigabe weiter, damit sein Zustand stimmt.
        let planned = planner.plan(event)
        guard AXIsProcessTrusted() else { return }
        planned.forEach(send)
    }

    private static func send(_ key: PostedKey) {
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: key.keyCode,
                                  keyDown: key.kind != .keyUp) else { return }
        if key.kind == .flagsChanged {
            event.type = .flagsChanged
        }
        // Immer ausdrücklich setzen, nie den Systemzustand erben: Der kann noch die
        // Markierung eines früheren Ereignisses tragen.
        event.flags = key.modifiers.reduce(into: CGEventFlags()) { $0.formUnion(mask($1)) }
        // Echte Funktions- und Pfeiltasten tragen diese Markierungen; Systemkürzel verlangen sie.
        if key.carriesFunctionFlag { event.flags.insert(.maskSecondaryFn) }
        if key.carriesNumericPadFlag { event.flags.insert(.maskNumericPad) }
        if key.isRepeat {
            event.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
        }
        // Der Tastaturtyp entscheidet bei ISO-Tastaturen, welche der Tasten `<` und `^` gemeint ist.
        event.setIntegerValueField(.keyboardEventKeyboardType, value: Int64(LMGetKbdType()))
        event.setIntegerValueField(.eventSourceUserData, value: SystemPointer.eventMarker)
        event.post(tap: .cghidEventTap)
    }

    private static func mask(_ modifier: KeyModifier) -> CGEventFlags {
        switch modifier {
        case .shift: .maskShift
        case .control: .maskControl
        case .option: .maskAlternate
        case .command: .maskCommand
        case .capsLock: .maskAlphaShift
        }
    }
}
