import SwiftUI
import TapTouchCore

/// Zeichnet die Bildschirmtastatur. Die Geometrie kommt aus `KeyboardLayout`,
/// dieselbe, mit der Berührungen ausgewertet werden.
struct KeyboardView: View {
    let size: CGSize
    let pressedKeys: Set<Int>
    /// Womit jede gedrückte Taste gerade wirkt. Eine vorgemerkte Sondertaste ist beim Drücken
    /// schon verbraucht; Blase und Taste sollen trotzdem zeigen, was getippt wird.
    let pressedKeyModifiers: [Int: Set<KeyModifier>]
    /// Sondertasten, auf denen ein Finger liegt.
    let heldModifiers: Set<KeyModifier>
    /// Angetippte Sondertasten, die für den nächsten Tastendruck gelten.
    let armedModifiers: Set<KeyModifier>
    let isCapsLockOn: Bool
    let labels: KeyLabelProvider

    private let layout = KeyboardLayout.standard

    private var activeModifiers: Set<KeyModifier> {
        heldModifiers.union(armedModifiers).union(isCapsLockOn ? [.capsLock] : [])
    }

    var body: some View {
        let tray = rect(layout.trayFrame)
        let gap = size.height * 0.006
        let rowHeight = tray.height / 5
        ZStack(alignment: .topLeading) {
            Color.clear
                .frame(width: tray.width, height: tray.height)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: size.height * 0.035))
                .position(x: tray.midX, y: tray.midY)

            ForEach(layout.keys) { key in
                let frame = rect(key.frame)
                let isPressed = pressedKeys.contains(key.id)
                ZStack {
                    RoundedRectangle(cornerRadius: size.height * 0.018)
                        .fill(fill(for: key, isPressed: isPressed))
                    Text(label(for: key))
                        .font(.system(size: rowHeight * (isWord(key) ? 0.24 : 0.34), weight: .medium))
                        .foregroundStyle(.primary)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                    if key.role == .capsLock, isCapsLockOn {
                        // Eingerastet: ein Punkt in der Taste, wie die Lampe einer echten Tastatur.
                        Circle()
                            .fill(Color.green)
                            .frame(width: rowHeight * 0.12, height: rowHeight * 0.12)
                            .offset(x: -frame.width * 0.32, y: -rowHeight * 0.28)
                    }
                }
                .frame(width: frame.width - 2 * gap, height: frame.height - 2 * gap)
                // Sofort aufleuchten, nach dem Abheben ausklingen.
                .animation(isPressed ? nil : .easeOut(duration: 0.35), value: isPressed)
                .position(x: frame.midX, y: frame.midY)
            }

            // Der Finger verdeckt die Taste: das Zeichen zusätzlich vergrößert daneben zeigen.
            ForEach(layout.keys.filter { $0.role == .character && pressedKeys.contains($0.id) }) { key in
                let frame = rect(key.frame)
                let side = rowHeight * 1.05
                // In der obersten Reihe ist darüber kein Platz, dort erscheint die Blase darunter.
                let above = frame.minY - side * 0.62 > 0
                Text(label(for: key))
                    .font(.system(size: side * 0.55, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: side, height: side)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: side * 0.24))
                    .position(x: frame.midX, y: above ? frame.minY - side * 0.62 : frame.maxY + side * 0.62)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func rect(_ normalized: CGRect) -> CGRect {
        CGRect(x: normalized.minX * size.width, y: normalized.minY * size.height,
               width: normalized.width * size.width, height: normalized.height * size.height)
    }

    private func label(for key: KeyboardKey) -> String {
        key.fixedLabel ?? labels.label(keyCode: key.keyCode,
                                       modifiers: pressedKeyModifiers[key.id] ?? activeModifiers)
    }

    /// Wörter wie „esc“ und „ctrl“ werden kleiner gesetzt als einzelne Zeichen.
    private func isWord(_ key: KeyboardKey) -> Bool {
        (key.fixedLabel?.count ?? 1) > 1
    }

    private func fill(for key: KeyboardKey, isPressed: Bool) -> Color {
        if isPressed { return Color.white.opacity(0.6) }
        if case .modifier(let modifier) = key.role {
            if heldModifiers.contains(modifier) { return Color.white.opacity(0.6) }
            // Vorgemerkt für den nächsten Tastendruck.
            if armedModifiers.contains(modifier) { return Color.accentColor.opacity(0.75) }
        }
        return Color.primary.opacity(0.08)
    }
}
