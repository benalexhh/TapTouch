import Testing
@testable import TapTouchCore

@Suite struct TextsTests {
    let german = Texts(language: .german)
    let english = Texts(language: .english)

    @Test func barTitles() {
        #expect(SurfaceMode.allCases.map(german.title(for:)) == ["Touchpad", "Tastatur", "Steuerung", "Kurzbefehle", "Desktop"])
        #expect(SurfaceMode.allCases.map(english.title(for:)) == ["Touchpad", "Keyboard", "Control", "Shortcuts", "Desktop"])
    }

    @Test func germanStatusLinesAreUnchanged() {
        #expect(german.title(for: AppStatus.tapDisconnected) == "Tap nicht angeschlossen")
        #expect(german.title(for: AppStatus.inputMonitoringMissing) == "Freigabe „Eingabeüberwachung“ fehlt")
        #expect(german.title(for: AppStatus.displayNotFound) == "Tap-Bildschirm nicht gefunden – läuft DisplayLink Manager?")
        #expect(german.title(for: AppStatus.displayMirrored) == "Tap-Bildschirm ist gespiegelt")
        #expect(german.title(for: AppStatus.accessibilityMissing) == "Freigabe „Bedienungshilfen“ fehlt")
        #expect(german.title(for: AppStatus.disabled) == "Touch ausgeschaltet")
        #expect(german.title(for: AppStatus.active) == "Touch aktiv")
    }

    @Test func englishStatusLines() {
        #expect(english.title(for: AppStatus.tapDisconnected) == "Tap not connected")
        #expect(english.title(for: AppStatus.inputMonitoringMissing) == "\"Input Monitoring\" permission is missing")
        #expect(english.title(for: AppStatus.displayNotFound) == "Tap display not found – is DisplayLink Manager running?")
        #expect(english.title(for: AppStatus.displayMirrored) == "Tap display is mirrored")
        #expect(english.title(for: AppStatus.accessibilityMissing) == "\"Accessibility\" permission is missing")
        #expect(english.title(for: AppStatus.disabled) == "Touch off")
        #expect(english.title(for: AppStatus.active) == "Touch active")
    }
}
