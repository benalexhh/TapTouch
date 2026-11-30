/// Alle Texte, die TapTouch selbst zeigt, je einmal deutsch und englisch.
///
/// Jeder Text entsteht über `pick`, damit keine Fassung fehlen kann.
public struct Texts: Sendable {
    public let language: Language

    public init(language: Language) {
        self.language = language
    }

    func pick(_ german: String, _ english: String) -> String {
        switch language {
        case .german: german
        case .english: english
        }
    }
}

// MARK: Leiste und Statuszeile

extension Texts {
    public func title(for mode: SurfaceMode) -> String {
        switch mode {
        case .touchpad: pick("Touchpad", "Touchpad")
        case .keyboard: pick("Tastatur", "Keyboard")
        case .keys: pick("Steuerung", "Control")
        case .dashboards: pick("Kurzbefehle", "Shortcuts")
        case .screen: pick("Desktop", "Desktop")
        }
    }

    public func title(for status: AppStatus) -> String {
        switch status {
        case .inputMonitoringMissing:
            pick("Freigabe „Eingabeüberwachung“ fehlt", "“Input Monitoring” permission is missing")
        case .tapDisconnected: pick("Tap nicht angeschlossen", "Tap not connected")
        case .displayNotFound:
            pick("Tap-Bildschirm nicht gefunden – läuft DisplayLink Manager?",
                 "Tap display not found – is DisplayLink Manager running?")
        case .displayMirrored: pick("Tap-Bildschirm ist gespiegelt", "Tap display is mirrored")
        case .accessibilityMissing:
            pick("Freigabe „Bedienungshilfen“ fehlt", "“Accessibility” permission is missing")
        case .disabled: pick("Touch ausgeschaltet", "Touch off")
        case .active: pick("Touch aktiv", "Touch active")
        }
    }
}
