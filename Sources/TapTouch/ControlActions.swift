import AppKit
import TapTouchCore

/// Führt aus, was die Steuerung auslöst.
final class ControlRunner {
    let volume = VolumeControl()
    /// Die aktuelle Belegung der Kacheln.
    var config: ControlConfig = .default
    /// Eine Kachel wurde ausgelöst: Index und, bei Fehlschlag, der Grund.
    var onFeedback: ((Int, String?) -> Void)?
    /// Der letzte Fehlschlag, für das Menü.
    private(set) var lastError: String?
    /// Löst Tastenkürzel mit der aktiven Tastaturbelegung auf.
    private let labels = KeyLabelProvider()
    /// Kurzbefehle, die gerade laufen (Name oder Kennung, womit sie gestartet wurden):
    /// Ein weiterer Tipp startet sie nicht noch einmal.
    private(set) var runningShortcuts: Set<String> = [] {
        didSet { if runningShortcuts != oldValue { onRunningChange?() } }
    }
    /// Eine Kachel der Steuerung wurde am Tap verschoben.
    var onTileMoved: ((Int, Int) -> Void)?
    /// Ein Kurzbefehl hat begonnen oder ist fertig.
    var onRunningChange: (() -> Void)?
    /// Kennung zu einem Kurzbefehl-Namen, falls genau ein Kurzbefehl so heißt.
    var resolveShortcutName: ((String) -> String?)?

    func perform(_ event: ControlEvent) {
        switch event {
        case .volumeChanged(let value):
            volume.setVolume(value)
        case .muteToggled:
            volume.toggleMute()
        case .mediaKey(let key):
            MediaKeySender.send(key)
        case .tileMoved(let from, let to):
            onTileMoved?(from, to)
        case .tileTriggered(let index):
            guard config.tiles.indices.contains(index) else { return }
            let tile = config.tiles[index]
            run(tile.action) { [weak self] error in
                if let error { self?.lastError = "„\(tile.title ?? "")“: \(error)" }
                self?.onFeedback?(index, error)
            }
        }
    }

    /// Nach dieser Zeit gilt ein Kurzbefehl als hängengeblieben; seine Kachel wird wieder frei.
    private static let shortcutTimeout: TimeInterval = 120

    /// Startet einen Kurzbefehl aus der Kurzbefehle-App und wartet auf sein Ende. `nil` bei Erfolg.
    private static func runShortcut(_ argument: String, called name: String) -> String? {
        let outcome: ProcessRunner.Outcome
        do {
            outcome = try ProcessRunner.run(URL(fileURLWithPath: "/usr/bin/shortcuts"), ["run", argument],
                                            timeout: shortcutTimeout)
        } catch {
            return "Kurzbefehle lassen sich nicht starten (\(error.localizedDescription))."
        }
        if outcome.timedOut {
            return "Kurzbefehl „\(name)“: nach \(Int(shortcutTimeout / 60)) Minuten nicht fertig."
        }
        guard outcome.status != 0 || outcome.crashed else { return nil }
        let firstLine = String(decoding: outcome.errorOutput, as: UTF8.self)
            .split(separator: "\n").first.map(String.init) ?? "Fehler \(outcome.status)"
        return "Kurzbefehl „\(name)“: \(firstLine)"
    }

    /// Führt die Aktion aus, ohne die Oberfläche aufzuhalten. `completion` kommt auf dem
    /// Main-Thread mit `nil` bei Erfolg, sonst mit dem Grund.
    func run(_ action: TileAction, completion: @escaping (String?) -> Void) {
        switch action {
        case .app(let bundleID):
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
                return completion("App „\(bundleID)“ ist nicht installiert.")
            }
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
                DispatchQueue.main.async { completion(error?.localizedDescription) }
            }
        case .keys(let combo):
            guard let keyCode = labels.keyCode(for: combo.key) else {
                return completion("Taste „\(combo.key)“ gibt es in der aktiven Belegung nicht.")
            }
            KeySender.post(.down(keyCode: keyCode, modifiers: combo.modifiers, isRepeat: false))
            KeySender.post(.up(keyCode: keyCode, modifiers: combo.modifiers))
            completion(nil)

        case .address(let text):
            guard let url = URL(string: text), url.scheme != nil, NSWorkspace.shared.open(url) else {
                return completion("Adresse „\(text)“ lässt sich nicht öffnen.")
            }
            completion(nil)

        case .shortcut(let name):
            // Über die Kennung starten, wenn der Name eindeutig ist: So läuft derselbe Kurzbefehl
            // nicht doppelt, wenn er auch auf Dash liegt.
            startShortcut(resolveShortcutName?(name) ?? name, called: name, completion: completion)
        }
    }

    /// Meldet einen Fehlschlag an einer Kachel: rot blinken, Grund ins Menü.
    func fail(tile index: Int, reason: String) {
        lastError = reason
        onFeedback?(index, reason)
    }

    /// Startet einen Kurzbefehl von Dash über seine Kennung, damit ein Umbenennen ihn nicht bricht.
    /// `completion` kommt nicht, wenn er schon läuft.
    func runShortcut(_ shortcut: ShortcutInfo, completion: @escaping (String?) -> Void) {
        startShortcut(shortcut.id, called: shortcut.name) { [weak self] error in
            if let error { self?.lastError = error }
            completion(error)
        }
    }

    private func startShortcut(_ argument: String, called name: String, completion: @escaping (String?) -> Void) {
        guard !runningShortcuts.contains(argument) else { return }
        runningShortcuts.insert(argument)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let error = Self.runShortcut(argument, called: name)
            DispatchQueue.main.async {
                self?.runningShortcuts.remove(argument)
                completion(error)
            }
        }
    }
}
