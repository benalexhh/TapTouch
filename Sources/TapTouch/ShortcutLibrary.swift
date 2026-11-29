import Foundation
import TapTouchCore

/// Die Kurzbefehle der Kurzbefehle-App. macOS meldet Änderungen nicht von selbst,
/// deshalb wird die Liste bei Bedarf und auf Wunsch regelmäßig neu abgefragt.
final class ShortcutLibrary {
    /// Stand der letzten gelungenen Abfrage.
    private(set) var available: [ShortcutInfo] = []
    /// Warum die letzte Abfrage fehlschlug; für das Menü.
    private(set) var lastError: String?
    /// Mindestens eine Abfrage ist gelungen: `available` ist der wirkliche Stand, auch wenn leer.
    private(set) var hasLoaded = false
    /// Liste oder Fehler haben sich geändert.
    var onChange: (() -> Void)?

    private static let timeout: TimeInterval = 5
    private static let pollInterval: TimeInterval = 5
    private var isQuerying = false
    private var timer: Timer?

    /// Fragt im Hintergrund neu ab. Läuft schon eine Abfrage, geschieht nichts.
    func refresh() {
        guard !isQuerying else { return }
        isQuerying = true
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let result = Self.query()
            DispatchQueue.main.async { self?.finish(result) }
        }
    }

    /// `true`: sofort und dann regelmäßig abfragen.
    func setPolling(_ on: Bool) {
        guard on != (timer != nil) else { return }
        timer?.invalidate()
        timer = nil
        guard on else { return }
        refresh()
        let timer = Timer(timeInterval: Self.pollInterval, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func finish(_ result: Result<[ShortcutInfo], QueryError>) {
        isQuerying = false
        let before = (available, lastError)
        switch result {
        case .success(let list):
            // Eine gelungene Abfrage gilt, auch wenn sie leer ist.
            available = list
            lastError = nil
            if !hasLoaded {
                hasLoaded = true
                onChange?()
                return
            }
        case .failure(let error):
            // Die letzte Liste bleibt stehen.
            lastError = "Kurzbefehle lassen sich nicht abfragen: \(error.reason)"
        }
        if before.0 != available || before.1 != lastError { onChange?() }
    }

    private struct QueryError: Error {
        let reason: String
    }

    /// Blockiert, bis `shortcuts list` fertig ist oder die Zeit abläuft. Nie auf dem Main-Thread.
    private static func query() -> Result<[ShortcutInfo], QueryError> {
        let outcome: ProcessRunner.Outcome
        do {
            outcome = try ProcessRunner.run(URL(fileURLWithPath: "/usr/bin/shortcuts"),
                                            ["list", "--show-identifiers"], timeout: timeout)
        } catch {
            return .failure(QueryError(reason: error.localizedDescription))
        }
        if outcome.timedOut {
            return .failure(QueryError(reason: "keine Antwort nach \(Int(timeout)) Sekunden."))
        }
        guard outcome.status == 0, !outcome.crashed else {
            let firstLine = String(decoding: outcome.errorOutput, as: UTF8.self).split(separator: "\n").first.map(String.init)
            return .failure(QueryError(reason: firstLine ?? (outcome.crashed ? "Der Befehl ist abgestürzt." : "Fehler \(outcome.status).")))
        }
        return .success(ShortcutList.parse(String(decoding: outcome.output, as: UTF8.self)))
    }
}
