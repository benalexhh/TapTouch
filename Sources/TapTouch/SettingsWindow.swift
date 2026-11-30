import AppKit
import SwiftUI
import TapTouchCore
import UniformTypeIdentifiers

/// Was das Einstellungsfenster zeigt. Wird bei jeder Änderung von Datei, Auswahl oder
/// Kurzbefehl-Liste frisch aus den Ablagen gelesen; das Fenster hält keinen eigenen Stand.
private final class SettingsModel: ObservableObject {
    @Published var tiles: [ControlTile] = []
    /// Leer: Die Datei ist in Ordnung und lässt sich hier ändern.
    @Published var fileProblems: [String] = []
    @Published var controlNote: String?
    /// Das Schreiben der Datei ist fehlgeschlagen.
    @Published var saveProblem: String?
    /// `false`, solange noch keine Abfrage der Kurzbefehle gelungen ist.
    @Published var shortcutsKnown = false
    @Published var shown: [ShortcutInfo] = []
    @Published var hidden: [ShortcutInfo] = []
    @Published var shortcutError: String?

    let controlStore: ControlConfigStore
    let dashStore: DashStore

    init(controlStore: ControlConfigStore, dashStore: DashStore) {
        self.controlStore = controlStore
        self.dashStore = dashStore
        controlStore.observe { [weak self] in self?.reload() }
        dashStore.observe { [weak self] in self?.reload() }
        reload()
    }

    func reload() {
        if let document = controlStore.document {
            tiles = document.tiles
            fileProblems = []
        } else {
            tiles = controlStore.config.tiles
            fileProblems = controlStore.problems.isEmpty
                ? ["Die Einstellungsdatei lässt sich gerade nicht lesen."] : controlStore.problems
        }
        let available = dashStore.library.available
        shown = dashStore.visible
        let shownIDs = Set(shown.map(\.id))
        hidden = available.filter { !shownIDs.contains($0.id) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        shortcutError = dashStore.library.lastError
        shortcutsKnown = dashStore.library.hasLoaded
    }

    var canEditControls: Bool { fileProblems.isEmpty }
    var controlsAreFull: Bool { tiles.count >= ControlLayout.maxTiles }
    var dashIsFull: Bool { shown.count >= DashSelection.maxShown }

    // MARK: Steuerung

    /// Holt die Datei frisch, ändert sie und schreibt sie. So gilt immer der aktuelle Stand,
    /// auch wenn die Datei inzwischen von Hand geändert wurde.
    /// `false`, wenn nichts geschrieben wurde.
    @discardableResult
    private func edit(_ change: (inout ControlDocument) -> Void) -> Bool {
        guard var document = controlStore.document else {
            reload()
            return false
        }
        // Die Datei wurde gerade von Hand geändert und das Fenster zeigt noch den alten Stand:
        // Dann träfe die Änderung womöglich die falsche Kachel.
        guard document.tiles == tiles else {
            reload()
            controlNote = "Die Datei wurde inzwischen geändert. Bitte noch einmal versuchen."
            return false
        }
        change(&document)
        // Ohne Wirkung (etwa an dieselbe Stelle gezogen): die Datei nicht anfassen.
        guard document.tiles != tiles else { return false }
        saveProblem = controlStore.save(document)
        reload()
        return saveProblem == nil
    }

    func addApps(_ urls: [URL]) {
        var notes: [String] = []
        edit { document in
            for url in urls {
                let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
                guard let bundleID = Bundle(url: url)?.bundleIdentifier else {
                    notes.append("„\(name)“ hat keine Kennung und lässt sich nicht hinzufügen.")
                    continue
                }
                if document.containsApp(bundleID: bundleID) {
                    notes.append("„\(name)“ hat schon eine Kachel.")
                } else if !document.addApp(bundleID: bundleID, title: name) {
                    notes.append("„\(name)“ passt nicht mehr: Die Steuerung fasst \(ControlLayout.maxTiles) Kacheln.")
                }
            }
        }
        controlNote = notes.isEmpty ? nil : notes.joined(separator: "\n")
    }

    func removeTile(at index: Int) {
        controlNote = nil
        edit { $0.remove(at: index) }
    }

    func moveTile(from source: IndexSet, to destination: Int) {
        guard let from = source.first else { return }
        controlNote = nil
        edit { $0.move(from: from, to: destination > from ? destination - 1 : destination) }
    }

    func openFile() {
        let editor = URL(fileURLWithPath: "/System/Applications/TextEdit.app")
        NSWorkspace.shared.open([controlStore.fileURL], withApplicationAt: editor,
                                configuration: NSWorkspace.OpenConfiguration())
    }

    // MARK: Dash

    func setShown(_ shortcut: ShortcutInfo, _ isShown: Bool) {
        var selection = dashStore.selection
        selection.setShown(shortcut, isShown, in: dashStore.library.available)
        dashStore.selection = selection
        reload()
    }

    func moveShortcut(from source: IndexSet, to destination: Int) {
        guard let from = source.first else { return }
        var selection = dashStore.selection
        selection.move(from: from, to: destination > from ? destination - 1 : destination,
                       in: dashStore.library.available)
        dashStore.selection = selection
        reload()
    }

    func openShortcutsApp() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Shortcuts.app"))
    }
}

private struct SettingsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        TabView {
            ControlsTab(model: model)
                .tabItem { Label("Steuerung", systemImage: "square.grid.2x2") }
            DashTab(model: model)
                .tabItem { Label("Kurzbefehle", systemImage: "bolt") }
        }
        .padding()
        .frame(width: 520, height: 500)
    }
}

private struct ControlsTab: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !model.canEditControls {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Die Einstellungsdatei hat ein Problem. Bis es behoben ist, lässt sich hier nichts ändern.",
                          systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    ForEach(model.fileProblems, id: \.self) { Text($0).font(.callout).foregroundStyle(.secondary) }
                }
            }
            List {
                ForEach(Array(model.tiles.enumerated()), id: \.offset) { index, tile in
                    HStack(spacing: 10) {
                        TileIcon(tile: tile)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(tile.title ?? "")
                            Text(kind(of: tile)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            model.removeTile(at: index)
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .help("Kachel entfernen")
                        .disabled(!model.canEditControls)
                    }
                }
                .onMove { model.moveTile(from: $0, to: $1) }
                .moveDisabled(!model.canEditControls)
            }
            if let problem = model.saveProblem {
                Label(problem, systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(.orange)
            }
            if let note = model.controlNote {
                Text(note).font(.callout).foregroundStyle(.secondary)
            }
            HStack {
                Button("Programm hinzufügen …") { chooseApps() }
                    .disabled(!model.canEditControls || model.controlsAreFull)
                if model.controlsAreFull {
                    Text("Die Steuerung fasst \(ControlLayout.maxTiles) Kacheln.").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Datei öffnen") { model.openFile() }
            }
            Text("Kacheln lassen sich durch Ziehen umsortieren. Tastenkürzel, Adressen und Kurzbefehle trägst du in der Datei ein.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 8)
    }

    private func kind(of tile: ControlTile) -> String {
        switch tile.action {
        case .app: "Programm"
        case .keys: "Tastenkürzel"
        case .shortcut: "Kurzbefehl"
        case .address: "Adresse"
        }
    }

    private func chooseApps() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.prompt = "Hinzufügen"
        panel.message = "Programme für die Steuerung auswählen"
        if panel.runModal() == .OK {
            model.controlNote = nil
            model.addApps(panel.urls)
        }
    }
}

/// Das Symbol einer Kachel wie auf dem Tap: das der App, sonst das eingetragene.
private struct TileIcon: View {
    let tile: ControlTile

    var body: some View {
        Group {
            if case .app(let bundleID) = tile.action,
               let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable()
            } else {
                Image(systemName: tile.symbol ?? "square.grid.2x2").font(.system(size: 15))
            }
        }
        .frame(width: 24, height: 24)
    }
}

private struct DashTab: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if model.shown.isEmpty && model.hidden.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    if model.shortcutsKnown {
                        Text("Es gibt noch keine Kurzbefehle.")
                        Text("Lege in der Kurzbefehle-App einen an; er erscheint dann hier.")
                            .font(.callout).foregroundStyle(.secondary)
                    } else {
                        Text("Die Kurzbefehle werden abgefragt …").foregroundStyle(.secondary)
                    }
                    Button("Kurzbefehle öffnen") { model.openShortcutsApp() }
                }
                .frame(maxWidth: .infinity)
                Spacer()
            } else {
                List {
                    Section("Auf dem Tap") {
                        if model.shown.isEmpty {
                            Text("Noch nichts eingeblendet.").foregroundStyle(.secondary)
                        }
                        ForEach(model.shown, id: \.id) { row($0, isShown: true) }
                            .onMove { model.moveShortcut(from: $0, to: $1) }
                    }
                    if !model.hidden.isEmpty {
                        Section("Ausgeblendet") {
                            ForEach(model.hidden, id: \.id) { row($0, isShown: false) }
                        }
                    }
                }
                HStack {
                    if model.dashIsFull {
                        Text("Die Ansicht fasst \(DashSelection.maxShown) Kurzbefehle.").font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Kurzbefehle öffnen") { model.openShortcutsApp() }
                }
                Text("Eingeblendete Kurzbefehle lassen sich durch Ziehen umsortieren. Neue Kurzbefehle sind zunächst ausgeblendet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let error = model.shortcutError {
                Label(error, systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(.orange)
            }
        }
        .padding(.top, 8)
    }

    private func row(_ shortcut: ShortcutInfo, isShown: Bool) -> some View {
        Toggle(isOn: Binding(get: { isShown }, set: { model.setShown(shortcut, $0) })) {
            Label(shortcut.name, systemImage: "bolt.fill")
        }
        .toggleStyle(.switch)
        .disabled(!isShown && model.dashIsFull)
    }
}

/// Das Einstellungsfenster. Es erscheint auf einem Bildschirm, der nicht das Tap ist.
final class SettingsWindowController: NSObject, NSWindowDelegate {
    /// Das Fenster wurde geöffnet oder geschlossen.
    var onVisibilityChange: (() -> Void)?
    private let model: SettingsModel
    private let pointer: SystemPointer
    private lazy var window: NSWindow = {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
        window.title = "TapTouch – Einstellungen"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        return window
    }()

    init(controlStore: ControlConfigStore, dashStore: DashStore, pointer: SystemPointer) {
        model = SettingsModel(controlStore: controlStore, dashStore: dashStore)
        self.pointer = pointer
    }

    /// Ohne das Fenster dafür anzulegen.
    private(set) var isOpen = false

    func show() {
        model.reload()
        if !window.isVisible, let screen = screenAwayFromTap() {
            let visible = screen.visibleFrame
            window.setFrameOrigin(NSPoint(x: visible.midX - window.frame.width / 2,
                                          y: visible.midY - window.frame.height / 2))
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        isOpen = true
        onVisibilityChange?()
    }

    func windowWillClose(_ notification: Notification) {
        isOpen = false
        onVisibilityChange?()
    }

    private func screenAwayFromTap() -> NSScreen? {
        let tap = pointer.tapDisplayBounds
        return NSScreen.screens.first { screen in
            guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                return false
            }
            return CGDisplayBounds(CGDirectDisplayID(number.uint32Value)) != tap
        } ?? NSScreen.main
    }
}
