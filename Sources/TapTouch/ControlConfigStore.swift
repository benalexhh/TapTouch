import Foundation
import TapTouchCore

/// Die Einstellungsdatei der Steuerung: anlegen, laden, beobachten.
/// Die App legt sie an, wenn sie fehlt, und schreibt sie nur neu, wenn im Einstellungsfenster
/// etwas geändert wird.
final class ControlConfigStore {
    /// Belegung oder Probleme haben sich geändert.
    var onChange: (() -> Void)?
    /// Nie wegen eines Fehlers leer: die zuletzt gültige Belegung, beim Start sonst die Startbelegung.
    private(set) var config: ControlConfig = .default
    /// Was an der Datei nicht stimmt; für das Menü.
    private(set) var problems: [String] = []

    let fileURL: URL
    private var watcher: FileWatcher?
    private var observers: [() -> Void] = []

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        fileURL = support.appendingPathComponent("TapTouch/steuerung.json")
    }

    func start() {
        let folder = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: fileURL.path) {
            try? ControlConfig.defaultFileContents.write(to: fileURL, atomically: true, encoding: .utf8)
        }
        load()
        watcher = FileWatcher(file: fileURL) { [weak self] in self?.reload() }
        watcher?.start()
    }

    func reload() {
        load()
        onChange?()
        observers.forEach { $0() }
    }

    /// Weitere Abnehmer neben `onChange`.
    func observe(_ block: @escaping () -> Void) {
        observers.append(block)
    }

    /// Die Datei zum Bearbeiten, frisch gelesen. `nil`, wenn sie fehlt oder Probleme hat.
    var document: ControlDocument? {
        (try? Data(contentsOf: fileURL)).flatMap(ControlDocument.init(data:))
    }

    /// Schreibt die Datei neu und lädt sie. `nil` bei Erfolg, sonst der Grund.
    func save(_ document: ControlDocument) -> String? {
        do {
            // Einem Link folgen, statt ihn durch eine Datei zu ersetzen.
            try document.fileData().write(to: fileURL.resolvingSymlinksInPath(), options: .atomic)
        } catch {
            return "Die Einstellungsdatei lässt sich nicht schreiben: \(error.localizedDescription)"
        }
        reload()
        return nil
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else {
            problems = ["Einstellungsdatei nicht lesbar: Die Datei fehlt oder lässt sich nicht öffnen."]
            return
        }
        let result = ControlConfig.parse(data, texts: texts)
        if let parsed = result.config {
            config = parsed
            problems = parsed.problems
        } else {
            // Die bisherige Belegung bleibt; beim Start ist das die Startbelegung.
            problems = ["Einstellungsdatei nicht lesbar: \(result.problem ?? "unbekannter Fehler")"]
        }
    }
}
