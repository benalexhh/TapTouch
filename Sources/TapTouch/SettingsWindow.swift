import AppKit
import SwiftUI
import TapTouchCore
import UniformTypeIdentifiers

/// Was das Einstellungsfenster zeigt. Wird bei jeder Änderung von Datei, Auswahl oder
/// Kurzbefehl-Liste frisch aus den Ablagen gelesen; das Fenster hält keinen eigenen Stand.
final class SettingsModel: ObservableObject {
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
    /// Für das Tastenkürzel-Feld: welche Taste welches Zeichen erzeugt.
    let keyLabels = KeyLabelProvider()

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
                ? [texts.settingsFileUnreadableNow] : controlStore.problems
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
            controlNote = texts.settingsFileChanged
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
                let name = appDisplayName(at: url)
                guard let bundleID = Bundle(url: url)?.bundleIdentifier else {
                    notes.append(texts.appHasNoIdentifier(name))
                    continue
                }
                if document.containsApp(bundleID: bundleID) {
                    notes.append(texts.appAlreadyHasTile(name))
                } else if !document.addApp(bundleID: bundleID) {
                    notes.append(texts.appDoesNotFit(name, limit: ControlLayout.maxTiles))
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

    // MARK: Seite eines Programms

    /// `expected`: die Programm-Kachel, für die das Blatt geöffnet wurde. Liegt dort inzwischen
    /// etwas anderes, wird nichts geändert. `false`, wenn nichts hinzugefügt wurde.
    func addMenuCommand(_ path: MenuPath, title: String?, symbol: String?, site: String?, to expected: ControlTile,
                        atTile tile: Int) -> Bool {
        controlNote = nil
        var added = false
        edit { document in
            guard document.holds(expected, atTile: tile) else { return }
            added = document.addMenuCommand(path, title: title, symbol: symbol, site: site, toTile: tile)
        }
        if !added { controlNote = texts.settingsFileChanged }
        return added
    }

    func removeShortcut(at index: Int, ofTile tile: Int) {
        controlNote = nil
        edit { $0.removeShortcut(at: index, ofTile: tile) }
    }

    func moveShortcut(from: Int, to: Int, ofTile tile: Int) {
        controlNote = nil
        edit { $0.moveShortcut(from: from, to: to, ofTile: tile) }
    }

    // MARK: Tastenkürzel

    /// Führt eine Änderung aus, die ihr Ergebnis nennt. Liefert die Meldung für das Blatt, wenn
    /// nichts gespeichert wurde; `nil`, wenn gespeichert ist oder es nichts zu ändern gab.
    private func change(onPage: Bool, site: String? = nil,
                        _ body: (inout ControlDocument) -> DocumentChange) -> String? {
        controlNote = nil
        var result: DocumentChange?
        let saved = edit { result = body(&$0) }
        switch result {
        case nil, .missing:
            return texts.settingsFileChanged
        case .saved:
            return saved ? nil : (saveProblem ?? texts.settingsFileChanged)
        case .unchanged:
            return nil
        case .full:
            if !onPage { return texts.controlsCapacity(ControlLayout.maxTiles) }
            return site == nil ? texts.pageCapacity(ControlLayout.maxPageShortcuts)
                               : texts.pageFullForSite(ControlLayout.maxPageShortcuts)
        case .duplicate:
            return texts.keyComboAlreadyThere
        }
    }

    /// Eine Tastenkürzel-Kachel auf die Hauptseite legen.
    func addKeys(_ combo: KeyCombo, title: String?, symbol: String?) -> String? {
        change(onPage: false) { $0.addKeys(combo, title: title, symbol: symbol) }
    }

    /// `expected`: die Programm-Kachel, für die das Blatt geöffnet wurde.
    func addKeys(_ combo: KeyCombo, title: String?, symbol: String?, site: String?, to expected: ControlTile,
                 atTile tile: Int) -> String? {
        change(onPage: true, site: site) { document in
            guard document.holds(expected, atTile: tile) else { return .missing }
            return document.addKeys(combo, title: title, symbol: symbol, site: site, toTile: tile)
        }
    }

    /// `expected`: die Tastenkürzel-Kachel der Hauptseite, für die das Blatt geöffnet wurde.
    func editKeyTile(_ expected: ControlTile, at index: Int, title: String?, symbol: String?,
                     keys: KeyCombo) -> String? {
        change(onPage: false) { document in
            guard document.holds(expected, atTile: index) else { return .missing }
            return document.editKeyTile(at: index, title: title, symbol: symbol, keys: keys)
        }
    }

    /// Ändert eine Kachel auf der Seite eines Programms, ganz oder gar nicht.
    /// `expected`: die Kachel, für die das Blatt geöffnet wurde. Liegt dort inzwischen eine
    /// andere, wird nichts geändert.
    /// `keys`: das Kürzel einer Tastenkürzel-Kachel; `alternates`: die weiteren Namen eines
    /// Menübefehls; beide `nil` lassen es, wie es ist. `site`: die Webseite; `nil` für keine.
    func updateShortcut(_ expected: ControlTile, at index: Int, ofTile tile: Int, title: String?, symbol: String?,
                        keys: KeyCombo?, alternates: [String]?, site: String?) -> String? {
        change(onPage: true, site: site) { document in
            guard document.holds(expected, at: index, ofTile: tile) else { return .missing }
            return document.editShortcut(at: index, ofTile: tile, title: title, symbol: symbol, keys: keys,
                                         alternates: alternates, site: site)
        }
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
                .tabItem { Label(texts.title(for: SurfaceMode.keys), systemImage: "square.grid.2x2") }
            DashTab(model: model)
                .tabItem { Label(texts.title(for: SurfaceMode.dashboards), systemImage: "bolt") }
        }
        .padding()
        .frame(width: 560, height: 720)
    }
}

private struct ControlsTab: View {
    @ObservedObject var model: SettingsModel
    /// Die gewählte Kachel; bei einem Programm erscheint darunter seine Seite.
    @State private var selection: Int?
    /// Was die gewählte Kachel tut. Liegt an ihrer Stelle etwas anderes, endet die Auswahl.
    @State private var selectedAction: TileAction?
    @State private var addingKeys = false
    @State private var editingKeys: KeyEditTarget?

    /// Das Blatt merkt sich, wofür es geöffnet wurde: Ändert sich die Datei darunter, schließt
    /// es, statt eine andere Kachel zu treffen.
    private struct KeyEditTarget: Identifiable {
        let id: Int
        let tile: ControlTile
    }

    private func isKeyTile(_ tile: ControlTile) -> Bool {
        if case .keys = tile.action { return true }
        return false
    }

    /// Die gewählte Kachel, wenn sie ein Programm ist.
    private var selectedApp: Int? {
        guard let selection, model.tiles.indices.contains(selection),
              case .app = model.tiles[selection].action else { return nil }
        return selection
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !model.canEditControls {
                VStack(alignment: .leading, spacing: 4) {
                    Label(texts.settingsFileHasProblem,
                          systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    ForEach(model.fileProblems, id: \.self) { Text($0).font(.callout).foregroundStyle(.secondary) }
                }
            }
            List(selection: $selection) {
                ForEach(Array(model.tiles.enumerated()), id: \.offset) { index, tile in
                    HStack(spacing: 10) {
                        TileIcon(tile: tile)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(displayTitle(tile))
                            Text(kind(of: tile)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if isKeyTile(tile) {
                            Button {
                                editingKeys = KeyEditTarget(id: index, tile: tile)
                            } label: {
                                Image(systemName: "pencil")
                            }
                            .buttonStyle(.borderless)
                            .help(texts.editTile)
                            .disabled(!model.canEditControls)
                        }
                        Button {
                            // Die Stellen verschieben sich: Die Auswahl gälte sonst einer anderen Kachel.
                            selection = nil
                            model.removeTile(at: index)
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .help(texts.removeTile)
                        .disabled(!model.canEditControls)
                    }
                    .contentShape(Rectangle())
                    .tag(index)
                    .simultaneousGesture(TapGesture(count: 2).onEnded {
                        if isKeyTile(tile), model.canEditControls {
                            editingKeys = KeyEditTarget(id: index, tile: tile)
                        }
                    })
                }
                .onMove {
                    selection = nil
                    model.moveTile(from: $0, to: $1)
                }
                .moveDisabled(!model.canEditControls)
            }
            if let problem = model.saveProblem {
                Label(problem, systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(.orange)
            }
            if let note = model.controlNote {
                Text(note).font(.callout).foregroundStyle(.secondary)
            }
            if let selectedApp {
                Divider()
                PageEditorView(model: model, tileIndex: selectedApp)
                Divider()
            }
            HStack {
                Button(texts.addApp) { chooseApps() }
                    .disabled(!model.canEditControls || model.controlsAreFull)
                Button(texts.addKeyCombo) { addingKeys = true }
                    .disabled(!model.canEditControls || model.controlsAreFull)
                Spacer()
                Button(texts.openFile) { model.openFile() }
            }
            if model.controlsAreFull {
                Text(texts.controlsCapacity(ControlLayout.maxTiles)).font(.callout).foregroundStyle(.secondary)
            }
            Text(texts.controlsHint)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 8)
        .sheet(isPresented: $addingKeys) {
            KeyTileSheet(keyLabels: model.keyLabels, showsSite: false, fallbackSymbol: "square.grid.2x2") { combo, title, symbol, _ in
                model.addKeys(combo, title: title, symbol: symbol)
            }
        }
        .sheet(item: $editingKeys) { target in
            KeyTileSheet(keyLabels: model.keyLabels, editing: target.tile, showsSite: false,
                         fallbackSymbol: "square.grid.2x2") { combo, title, symbol, _ in
                model.editKeyTile(target.tile, at: target.id, title: title, symbol: symbol, keys: combo)
            }
        }
        .onChange(of: selection) {
            selectedAction = selection.flatMap { model.tiles.indices.contains($0) ? model.tiles[$0].action : nil }
        }
        .onChange(of: model.tiles) {
            if let editingKeys, !(model.tiles.indices.contains(editingKeys.id)
                && model.tiles[editingKeys.id] == editingKeys.tile) {
                self.editingKeys = nil
            }
            guard let selection else { return }
            if !model.tiles.indices.contains(selection) || model.tiles[selection].action != selectedAction {
                self.selection = nil
            }
        }
    }

    private func kind(of tile: ControlTile) -> String {
        switch tile.action {
        case .app: tile.hasPage ? texts.kindAppWithShortcuts(tile.shortcuts.count) : texts.kindApp
        case .keys: texts.kindKeys
        case .menu: texts.kindKeys
        case .shortcut: texts.kindShortcut
        case .address: texts.kindAddress
        }
    }

    private func chooseApps() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.prompt = texts.addPrompt
        panel.message = texts.addMessage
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
                        Text(texts.noShortcutsYet)
                        Text(texts.createShortcutHint)
                            .font(.callout).foregroundStyle(.secondary)
                    } else {
                        Text(texts.shortcutsLoading).foregroundStyle(.secondary)
                    }
                    Button(texts.openShortcutsApp) { model.openShortcutsApp() }
                }
                .frame(maxWidth: .infinity)
                Spacer()
            } else {
                List {
                    Section(texts.sectionOnTap) {
                        if model.shown.isEmpty {
                            Text(texts.nothingShownYet).foregroundStyle(.secondary)
                        }
                        ForEach(model.shown, id: \.id) { row($0, isShown: true) }
                            .onMove { model.moveShortcut(from: $0, to: $1) }
                    }
                    if !model.hidden.isEmpty {
                        Section(texts.sectionHidden) {
                            ForEach(model.hidden, id: \.id) { row($0, isShown: false) }
                        }
                    }
                }
                HStack {
                    if model.dashIsFull {
                        Text(texts.dashCapacity(DashSelection.maxShown)).font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(texts.openShortcutsApp) { model.openShortcutsApp() }
                }
                Text(texts.dashHint)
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
        window.title = texts.settingsWindowTitle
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
