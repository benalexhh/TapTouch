import Foundation
import TapTouchCore

/// Welche Kurzbefehle Dash zeigt: die gespeicherte Auswahl zusammen mit der aktuellen Liste.
final class DashStore {
    private static let defaultsKey = "dashSelection"

    let library: ShortcutLibrary
    private var observers: [() -> Void] = []

    var selection: DashSelection {
        didSet {
            guard selection != oldValue else { return }
            save()
            notify()
        }
    }

    init(library: ShortcutLibrary) {
        self.library = library
        let saved = UserDefaults.standard.data(forKey: Self.defaultsKey)
        selection = saved.flatMap { try? JSONDecoder().decode(DashSelection.self, from: $0) } ?? DashSelection()
        library.onChange = { [weak self] in self?.libraryChanged() }
    }

    /// Die Kacheln von Dash, in Reihenfolge.
    var visible: [ShortcutInfo] {
        selection.visible(in: library.available)
    }

    /// `block` kommt, wenn sich die Kacheln, die Liste der Kurzbefehle oder ihr Fehler ändern.
    func observe(_ block: @escaping () -> Void) {
        observers.append(block)
    }

    private func libraryChanged() {
        // Aktuelle Namen und Kennungen merken, damit die Zuordnung auch den nächsten Wechsel übersteht.
        var synced = selection
        synced.sync(with: library.available)
        if synced != selection {
            selection = synced       // meldet selbst
        } else {
            notify()
        }
    }

    private func notify() {
        observers.forEach { $0() }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(selection) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
    }
}
