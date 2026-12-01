import AppKit
import SwiftUI
import TapTouchCore

/// Nimmt im Einstellungsfenster einen Tastendruck auf. Solange die Aufnahme läuft, erreicht kein
/// Tastendruck das Fenster: ⌘W schließt es nicht, Return löst keinen Knopf aus.
/// Kürzel, die macOS selbst abfängt, kommen hier nie an; dafür hat das Feld Schalter.
final class KeyRecorder: ObservableObject {
    @Published private(set) var isRecording = false
    private var capture = KeyCapture()
    private var monitor: Any?
    private var resignObserver: NSObjectProtocol?

    private static let escapeKeyCode: UInt16 = 53

    /// `onKey` bekommt den ersten Druck einer Taste, die keine reine Zusatztaste ist; es wird
    /// dann nicht mehr aufgenommen. `esc` allein beendet die Aufnahme ohne `onKey`.
    /// Bleibt die Taste gehalten, erreicht auch ihre Wiederholung das Fenster nicht.
    func start(onKey: @escaping (_ virtualKey: Int, _ modifiers: Set<KeyModifier>) -> Void) {
        stop()
        capture.start()
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            guard let self else { return event }
            if event.type == .keyUp {
                self.capture.keyReleased()
                self.sync()
                return event
            }
            let verdict = self.capture.keyDown(isRepeat: event.isARepeat)
            self.sync()
            switch verdict {
            case .pass:
                return event
            case .swallow:
                return nil
            case .capture:
                let modifiers = Self.modifiers(of: event.modifierFlags)
                if !(event.keyCode == Self.escapeKeyCode && modifiers.isEmpty) {
                    onKey(Int(event.keyCode), modifiers)
                }
                return nil
            }
        }
        // Ist das Fenster nicht mehr vorn, kämen die Tasten ohnehin nicht mehr an.
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.stop()
        }
    }

    func stop() {
        capture.stop()
        sync()
    }

    /// Gleicht Anzeige und Monitor mit dem Ablauf ab: Ist er zu Ende, hört niemand mehr mit.
    private func sync() {
        if isRecording != capture.isRecording { isRecording = capture.isRecording }
        guard !capture.isActive else { return }
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
    }

    deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
    }

    /// Fn und die Feststelltaste zählen nicht.
    private static func modifiers(of flags: NSEvent.ModifierFlags) -> Set<KeyModifier> {
        var modifiers: Set<KeyModifier> = []
        if flags.contains(.control) { modifiers.insert(.control) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        if flags.contains(.command) { modifiers.insert(.command) }
        return modifiers
    }
}

/// Das Feld „Tastenkürzel“: aufnehmen, oder mit vier Schaltern und einer Tastenauswahl einstellen.
struct KeyComboField: View {
    @Binding var combo: KeyCombo?
    let keyLabels: KeyLabelProvider
    @StateObject private var recorder = KeyRecorder()
    /// Die Schalter gelten auch schon, bevor eine Taste gewählt ist.
    @State private var modifiers: Set<KeyModifier>
    @State private var key: String?
    /// Die zuletzt gedrückte Taste ließ sich nicht verwenden.
    @State private var refused = false

    init(combo: Binding<KeyCombo?>, keyLabels: KeyLabelProvider) {
        _combo = combo
        self.keyLabels = keyLabels
        _modifiers = State(initialValue: combo.wrappedValue?.modifiers ?? [])
        _key = State(initialValue: combo.wrappedValue?.key)
    }

    private static let switches: [(KeyModifier, String)] =
        [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]

    private var choices: [String] {
        KeyEntry.choices(current: key) { keyLabels.keyCode(for: $0) != nil }
    }

    var body: some View {
        LabeledContent(texts.labelKeyCombo) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Text(combo.map { texts.notation(for: $0) } ?? texts.noKeyCombo)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(combo == nil ? .secondary : .primary)
                        .frame(minWidth: 90, alignment: .leading)
                    Button(recorder.isRecording ? texts.recording : texts.record) {
                        if recorder.isRecording { recorder.stop() } else { record() }
                    }
                }
                HStack(spacing: 6) {
                    ForEach(Self.switches, id: \.0) { modifier, label in
                        Toggle(label, isOn: Binding(
                            get: { modifiers.contains(modifier) },
                            set: { isOn in
                                if isOn { modifiers.insert(modifier) } else { modifiers.remove(modifier) }
                                apply()
                            }))
                            .toggleStyle(.button)
                    }
                    Picker(texts.labelKey, selection: Binding(get: { key }, set: { newKey in
                        key = newKey
                        apply()
                    })) {
                        if key == nil { Text(texts.chooseKey).tag(String?.none) }
                        ForEach(choices, id: \.self) { choice in
                            Text(texts.keyName(choice)).tag(String?.some(choice))
                        }
                    }
                    .fixedSize()
                    .padding(.leading, 8)
                }
                if refused {
                    Text(texts.keyNotUsable).font(.callout).foregroundStyle(.orange)
                }
                Text(texts.systemKeysHint).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onDisappear { recorder.stop() }
    }

    /// Schalter oder Auswahl wurden bedient.
    private func apply() {
        // Wer die Schalter bedient, nimmt nicht mehr auf: Sonst ersetzte der nächste Tastendruck
        // (etwa im Feld „Name“) still das eingestellte Kürzel.
        recorder.stop()
        refused = false
        combo = key.map { KeyCombo(modifiers: modifiers, key: $0) }
    }

    private func record() {
        refused = false
        recorder.start { virtualKey, pressed in
            guard let recorded = usable(virtualKey: virtualKey, modifiers: pressed) else {
                refused = true
                return
            }
            modifiers = recorded.modifiers
            key = recorded.key
            combo = recorded
        }
    }

    /// Das Kürzel zu einem Tastendruck, wenn die Datei es schreiben und TapTouch es über
    /// dieselbe Taste wieder senden kann.
    private func usable(virtualKey: Int, modifiers: Set<KeyModifier>) -> KeyCombo? {
        guard let code = UInt16(exactly: virtualKey) else { return nil }
        let character = keyLabels.label(keyCode: code, modifiers: []).lowercased()
        guard let combo = KeyEntry.combo(virtualKey: virtualKey, character: character, modifiers: modifiers),
              keyLabels.keyCode(for: combo.key) == code else { return nil }
        return combo
    }
}
