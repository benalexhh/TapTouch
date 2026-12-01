import AppKit
import SwiftUI
import TapTouchCore

/// Das Symbol, das eine Kachel einer Programm-Seite ohne eigenes zeigt.
func defaultPageSymbol(for tile: ControlTile) -> String {
    if case .menu = tile.action { return SymbolCatalog.menuDefault }
    return "keyboard"
}

/// Die Seite eines Programms im Einstellungsfenster: ihre Kacheln ansehen, umsortieren,
/// entfernen, bearbeiten, und Menübefehle und Tastenkürzel hinzufügen.
struct PageEditorView: View {
    @ObservedObject var model: SettingsModel
    /// Die Stelle der Programm-Kachel in der Steuerung.
    let tileIndex: Int
    @State private var adding: AddTarget?
    @State private var addingKeys: AddTarget?
    @State private var editing: EditTarget?

    /// Die Blätter merken sich, wofür sie geöffnet wurden: Ändert sich die Datei darunter,
    /// schließen sie, statt eine andere Kachel zu treffen.
    private struct AddTarget: Identifiable {
        let id = UUID()
        let tile: ControlTile
    }

    private struct EditTarget: Identifiable {
        let id: Int
        let shortcut: ControlTile
    }

    private var tile: ControlTile? {
        model.tiles.indices.contains(tileIndex) ? model.tiles[tileIndex] : nil
    }

    var body: some View {
        if let tile, case .app(let bundleID) = tile.action {
            VStack(alignment: .leading, spacing: 8) {
                Text(displayTitle(tile)).font(.headline)
                if tile.shortcuts.isEmpty {
                    Text(texts.pageEmpty).font(.callout).foregroundStyle(.secondary)
                } else {
                    List {
                        ForEach(Array(tile.shortcuts.enumerated()), id: \.offset) { index, shortcut in
                            row(shortcut, at: index)
                        }
                        .onMove { source, destination in
                            guard let from = source.first else { return }
                            model.moveShortcut(from: from, to: destination > from ? destination - 1 : destination,
                                               ofTile: tileIndex)
                        }
                        .moveDisabled(!model.canEditControls)
                    }
                    .frame(height: 170)
                }
                // Ob noch Platz ist, hängt von der Webseite ab: Das entscheidet das Blatt.
                HStack {
                    Button(texts.addMenuCommand) { adding = AddTarget(tile: tile) }
                    Button(texts.addKeyCombo) { addingKeys = AddTarget(tile: tile) }
                }
                .disabled(!model.canEditControls)
            }
            .sheet(item: $addingKeys) { target in
                KeyTileSheet(keyLabels: model.keyLabels, showsSite: true, fallbackSymbol: "keyboard") { combo, title, symbol, site in
                    model.addKeys(combo, title: title, symbol: symbol, site: site, to: target.tile, atTile: tileIndex)
                }
            }
            .sheet(item: $adding) { target in
                MenuCommandSheet(bundleID: bundleID, existing: target.tile.shortcuts) { path, title, symbol, site in
                    model.addMenuCommand(path, title: title, symbol: symbol, site: site, to: target.tile, atTile: tileIndex)
                }
            }
            .sheet(item: $editing) { target in
                ShortcutEditSheet(bundleID: bundleID, tile: target.shortcut, keyLabels: model.keyLabels) { title, symbol, keys, alternates, site in
                    model.updateShortcut(target.shortcut, at: target.id, ofTile: tileIndex, title: title,
                                         symbol: symbol, keys: keys, alternates: alternates, site: site)
                }
            }
            .onChange(of: model.tiles) {
                let current = self.tile
                if let adding, current != adding.tile { self.adding = nil }
                if let addingKeys, current != addingKeys.tile { self.addingKeys = nil }
                if let editing, !(current?.shortcuts.indices.contains(editing.id) == true
                    && current?.shortcuts[editing.id] == editing.shortcut) {
                    self.editing = nil
                }
            }
        }
    }

    private func row(_ shortcut: ControlTile, at index: Int) -> some View {
        HStack(spacing: 10) {
            Image(systemName: shortcut.symbol ?? defaultPageSymbol(for: shortcut))
                .font(.system(size: 15))
                .frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(displayTitle(shortcut))
                Text(description(of: shortcut)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if let site = shortcut.site {
                Text(site).font(.caption).foregroundStyle(.secondary)
            }
            Button {
                editing = EditTarget(id: index, shortcut: shortcut)
            } label: {
                Image(systemName: "pencil")
            }
            .buttonStyle(.borderless)
            .help(texts.editTile)
            .disabled(!model.canEditControls)
            Button {
                model.removeShortcut(at: index, ofTile: tileIndex)
            } label: {
                Image(systemName: "minus.circle")
            }
            .buttonStyle(.borderless)
            .help(texts.removeTile)
            .disabled(!model.canEditControls)
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            if model.canEditControls { editing = EditTarget(id: index, shortcut: shortcut) }
        }
    }

    /// Was die Kachel tut: der Weg durchs Menü samt Ersatz-Kürzel, oder das Tastenkürzel.
    private func description(of shortcut: ControlTile) -> String {
        switch shortcut.action {
        case .menu(let path):
            let fallback = path.fallback.map { "   " + texts.notation(for: $0) } ?? ""
            return path.names.joined(separator: " › ") + fallback
        case .keys(let combo):
            return texts.notation(for: combo)
        case .app, .shortcut, .address:
            return ""
        }
    }
}

/// Name, Symbol und Webseite einer Kachel ändern; bei einem Tastenkürzel auch das Kürzel, bei
/// einem Menübefehl seine weiteren Namen.
struct ShortcutEditSheet: View {
    let tile: ControlTile
    let keyLabels: KeyLabelProvider
    /// Titel, Symbol, bei Tastenkürzeln das Kürzel, bei Menübefehlen die weiteren Namen, und die
    /// Webseite. Liefert die Meldung, wenn nichts gespeichert wurde.
    let onSave: (String?, String?, KeyCombo?, [String]?, String?) -> String?
    @State private var combo: KeyCombo?
    @State private var problem: String?
    @StateObject private var loader: MenuLoader
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var symbol: String?
    @State private var alternates: [String]
    @State private var siteText: String

    init(bundleID: String, tile: ControlTile, keyLabels: KeyLabelProvider,
         onSave: @escaping (String?, String?, KeyCombo?, [String]?, String?) -> String?) {
        self.tile = tile
        self.keyLabels = keyLabels
        self.onSave = onSave
        if case .keys(let existing) = tile.action {
            _combo = State(initialValue: existing)
        } else {
            _combo = State(initialValue: nil)
        }
        _loader = StateObject(wrappedValue: MenuLoader(bundleID: bundleID))
        _name = State(initialValue: tile.title ?? "")
        _symbol = State(initialValue: tile.symbol)
        _siteText = State(initialValue: tile.site ?? "")
        if case .menu(let path) = tile.action {
            _alternates = State(initialValue: path.alternates)
        } else {
            _alternates = State(initialValue: [])
        }
    }

    private var menuPath: MenuPath? {
        if case .menu(let path) = tile.action { return path }
        return nil
    }

    private var isKeyTile: Bool {
        if case .keys = tile.action { return true }
        return false
    }

    /// Die anderen Einträge desselben Menüs, die sich als weiterer Name anbieten.
    private var candidates: [String] {
        guard let menuPath, case .loaded(let menus) = loader.state else { return [] }
        var level = menus
        for name in menuPath.names.dropLast() {
            guard let node = level.first(where: { $0.title == name }) else { return [] }
            level = node.children
        }
        var seen: Set<String> = []
        return level.map(\.title).filter { title in
            !title.isEmpty && title != menuPath.names.last && !alternates.contains(title) && seen.insert(title).inserted
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Form {
                TextField(texts.labelName, text: $name, prompt: Text(defaultName))
                LabeledContent(texts.labelSymbol) {
                    SymbolPicker(symbol: $symbol, fallback: defaultPageSymbol(for: tile))
                }
                if isKeyTile { KeyComboField(combo: $combo, keyLabels: keyLabels) }
                SiteFieldRow(text: $siteText)
            }
            if !SiteField(siteText).isValid {
                Text(texts.siteNotAHost).font(.callout).foregroundStyle(.orange)
            }
            if let problem {
                Text(problem).font(.callout).foregroundStyle(.orange)
            }
            if menuPath != nil {
                VStack(alignment: .leading, spacing: 6) {
                    Text(texts.otherNames).font(.headline)
                    Text(texts.otherNamesHint).font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(alternates, id: \.self) { alternate in
                        HStack {
                            Text(alternate)
                            Spacer()
                            Button {
                                alternates.removeAll { $0 == alternate }
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)
                            .help(texts.removeOtherName)
                        }
                    }
                    if case .loaded = loader.state {
                        Menu(texts.chooseOtherName) {
                            ForEach(candidates, id: \.self) { candidate in
                                Button(candidate) { alternates.append(candidate) }
                            }
                        }
                        .disabled(candidates.isEmpty)
                        .fixedSize()
                    } else {
                        MenuLoadStatus(loader: loader)
                    }
                }
            }
            HStack {
                Spacer()
                Button(texts.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(texts.save) {
                    problem = onSave(name, symbol, isKeyTile ? combo : nil, menuPath == nil ? nil : alternates,
                                     SiteField(siteText).host)
                    if problem == nil { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!SiteField(siteText).isValid || (isKeyTile && combo == nil))
            }
        }
        .padding(20)
        .frame(width: 460)
        .onChange(of: combo) { problem = nil }
        .onChange(of: siteText) { problem = nil }
        .onAppear {
            if menuPath != nil { loader.load() }
        }
    }

    /// Wie die Kachel ohne eigenen Titel heißt.
    private var defaultName: String {
        displayTitle(ControlTile(title: nil, symbol: nil, action: combo.map { .keys($0) } ?? tile.action))
    }
}
