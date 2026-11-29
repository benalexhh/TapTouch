import Foundation

/// Meldet jede Änderung an einer Datei, egal wie gespeichert wird: Manche Editoren ersetzen
/// die Datei (das sieht nur der Ordner), andere schreiben in sie hinein (das sieht nur die Datei).
final class FileWatcher {
    private let file: URL
    private let onChange: () -> Void
    private var fileSource: DispatchSourceFileSystemObject?
    private var folderSource: DispatchSourceFileSystemObject?
    private var pending: DispatchWorkItem?
    private var retry: DispatchWorkItem?

    /// `onChange` kommt auf der Hauptschlange, einmal je Speichern.
    init(file: URL, onChange: @escaping () -> Void) {
        self.file = file
        self.onChange = onChange
    }

    func start() {
        rearm()
    }

    /// Beide Beobachter neu ansetzen: Nach einem Ersetzen zeigen die alten auf die alte Datei
    /// oder den alten Ordner.
    private func rearm() {
        fileSource?.cancel()
        folderSource?.cancel()
        fileSource = source(for: file, events: [.write, .extend, .delete, .rename])
        folderSource = source(for: file.deletingLastPathComponent(), events: [.write, .delete, .rename])

        retry?.cancel()
        retry = nil
        if folderSource == nil {
            // Der Ordner fehlt gerade: nachsehen, bis er wieder da ist.
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.rearm()
                if self.folderSource != nil { self.onChange() }
            }
            retry = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
        }
    }

    private func source(for url: URL, events: DispatchSource.FileSystemEvent) -> DispatchSourceFileSystemObject? {
        let descriptor = open(url.path, O_EVTONLY)
        guard descriptor >= 0 else { return nil }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: events, queue: .main)
        source.setEventHandler { [weak self] in self?.schedule() }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        return source
    }

    /// Ein Speichern löst mehrere Meldungen aus: kurz warten, einmal melden.
    private func schedule() {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.rearm()
            self.onChange()
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
    }
}
