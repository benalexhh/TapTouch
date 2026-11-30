import AppKit
import SwiftUI
import TapTouchCore

/// Liest die Menüs eines Programms im Hintergrund, für die Blätter des Einstellungsfensters.
final class MenuLoader: ObservableObject {
    enum State {
        case loading
        case loaded([MenuNode])
        case failed(MenuReader.Failure)
    }

    @Published private(set) var state: State = .loading
    let bundleID: String
    /// So oft wird nach dem Starten des Programms noch nachgelesen.
    private var attemptsLeft = 0

    init(bundleID: String) {
        self.bundleID = bundleID
    }

    var appName: String { appDisplayName(bundleID: bundleID) ?? bundleID }

    func load() {
        state = .loading
        read()
    }

    /// Startet das Programm, ohne es nach vorn zu holen, und liest danach seine Menüs.
    func launch() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, _ in }
        attemptsLeft = 10
        load()
    }

    private func read() {
        let bundleID = bundleID
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = MenuReader.read(bundleID: bundleID)
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .success(let menus) where !menus.isEmpty:
                    self.attemptsLeft = 0
                    self.state = .loaded(menus)
                case .failure(.notTrusted):
                    self.state = .failed(.notTrusted)
                default:
                    // Ein gerade gestartetes Programm hat seine Menüs noch nicht.
                    if self.attemptsLeft > 0 {
                        self.attemptsLeft -= 1
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.read() }
                    } else if case .failure(let failure) = result {
                        self.state = .failed(failure)
                    } else {
                        self.state = .failed(.noAnswer)
                    }
                }
            }
        }
    }
}

/// Was im Feld „Webseite“ steht: leer (keine Webseite), ein Rechnername, oder nicht lesbar.
struct SiteField {
    /// Der Rechnername, klein und ohne `www.`; `nil`, wenn das Feld leer oder nicht lesbar ist.
    let host: String?
    /// `false`: Es steht etwas im Feld, das kein Rechnername ist.
    let isValid: Bool

    init(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        host = trimmed.isEmpty ? nil : SiteIcon.host(from: trimmed)
        isValid = trimmed.isEmpty || host != nil
    }
}

/// Die Zeile „Webseite“ in den Blättern.
struct SiteFieldRow: View {
    @Binding var text: String

    var body: some View {
        TextField(texts.labelSite, text: $text, prompt: Text(verbatim: "youtube.com"))
            .help(texts.siteHint)
    }
}

/// Was statt der Auswahl erscheint, solange die Menüs nicht da sind.
struct MenuLoadStatus: View {
    @ObservedObject var loader: MenuLoader

    var body: some View {
        switch loader.state {
        case .loaded:
            EmptyView()
        case .loading:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(texts.readingMenus).foregroundStyle(.secondary)
            }
        case .failed(.notRunning):
            VStack(alignment: .leading, spacing: 8) {
                Text(texts.menusNeedRunningApp(loader.appName)).foregroundStyle(.secondary)
                Button(texts.launchApp(loader.appName)) { loader.launch() }
            }
        case .failed(.notTrusted):
            Label(texts.title(for: AppStatus.accessibilityMissing), systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        case .failed(.noAnswer):
            Label(texts.appNotResponding(loader.appName), systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        }
    }
}

/// Das Blatt „Menübefehl hinzufügen“: Menü, Befehl, bei Untermenüs ein dritter Schritt, Name, Symbol.
struct MenuCommandSheet: View {
    /// Die Kacheln, die schon auf der Seite liegen.
    let existing: [ControlTile]
    /// Befehl, Titel, Symbol, Webseite. `false`, wenn der Befehl nicht hinzugefügt werden konnte.
    let onAdd: (MenuPath, String?, String?, String?) -> Bool
    @StateObject private var loader: MenuLoader
    @Environment(\.dismiss) private var dismiss

    @State private var menuIndex: Int?
    @State private var commandIndex: Int?
    @State private var subIndex: Int?
    @State private var name = ""
    /// Der Name wurde von Hand geändert und folgt der Auswahl nicht mehr.
    @State private var nameIsOwn = false
    @State private var symbol: String?
    @State private var siteText = ""

    init(bundleID: String, existing: [ControlTile], onAdd: @escaping (MenuPath, String?, String?, String?) -> Bool) {
        self.existing = existing
        self.onAdd = onAdd
        _loader = StateObject(wrappedValue: MenuLoader(bundleID: bundleID))
    }

    private var menus: [MenuNode] {
        if case .loaded(let menus) = loader.state { return menus }
        return []
    }
    private var menu: MenuNode? { menuIndex.flatMap { menus.indices.contains($0) ? menus[$0] : nil } }
    private var command: MenuNode? {
        guard let menu, let commandIndex, menu.children.indices.contains(commandIndex) else { return nil }
        return menu.children[commandIndex]
    }
    private var subCommand: MenuNode? {
        guard let command, let subIndex, command.children.indices.contains(subIndex) else { return nil }
        return command.children[subIndex]
    }
    private var hasSubmenu: Bool { command.map { !$0.children.isEmpty } ?? false }

    /// Der gewählte Befehl; `nil`, solange die Auswahl nicht bei einem Befehl angekommen ist.
    private var chosen: (path: MenuPath, title: String)? {
        guard let menu, let command else { return nil }
        if hasSubmenu {
            guard let subCommand else { return nil }
            return (MenuPath(names: [menu.title, command.title, subCommand.title], fallback: subCommand.shortcut),
                    subCommand.title)
        }
        return (MenuPath(names: [menu.title, command.title], fallback: command.shortcut), command.title)
    }

    private var isOnPage: Bool {
        guard let chosen else { return false }
        return existing.contains { tile in
            if case .menu(let other) = tile.action { return MenuCommand.isSame(other, chosen.path) }
            return false
        }
    }
    private var site: SiteField { SiteField(siteText) }
    /// Für die gewählte Webseite (oder ohne) passt keine Kachel mehr auf die Seite.
    private var pageIsFull: Bool { site.isValid && !PageView.canAdd(site: site.host, to: existing) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if case .loaded = loader.state {
                Form {
                    Picker(texts.labelMenu, selection: $menuIndex) {
                        Text(texts.chooseMenu).tag(Int?.none)
                        ForEach(Array(menus.enumerated()), id: \.offset) { index, node in
                            Text(node.title).tag(Int?.some(index))
                        }
                    }
                    Picker(texts.labelCommand, selection: $commandIndex) {
                        Text(texts.chooseCommand).tag(Int?.none)
                        ForEach(entries(of: menu), id: \.index) { entry in
                            Text(entry.label).tag(Int?.some(entry.index))
                        }
                    }
                    .disabled(menu == nil)
                    if hasSubmenu {
                        Picker(texts.labelSubmenu, selection: $subIndex) {
                            Text(texts.chooseCommand).tag(Int?.none)
                            ForEach(entries(of: command), id: \.index) { entry in
                                Text(entry.label).tag(Int?.some(entry.index))
                            }
                        }
                    }
                    TextField(texts.labelName, text: Binding(get: { name }, set: { newValue in
                        name = newValue
                        nameIsOwn = newValue != (chosen?.title ?? "")
                    }))
                    LabeledContent(texts.labelSymbol) {
                        SymbolPicker(symbol: $symbol, fallback: SymbolCatalog.menuDefault)
                    }
                    SiteFieldRow(text: $siteText)
                }
                if isOnPage {
                    Text(texts.commandAlreadyOnPage).font(.callout).foregroundStyle(.orange)
                } else if !site.isValid {
                    Text(texts.siteNotAHost).font(.callout).foregroundStyle(.orange)
                } else if pageIsFull {
                    Text(site.host == nil ? texts.pageCapacity(ControlLayout.maxPageShortcuts)
                                          : texts.pageFullForSite(ControlLayout.maxPageShortcuts))
                        .font(.callout).foregroundStyle(.orange)
                }
            } else {
                MenuLoadStatus(loader: loader)
                    .frame(maxWidth: .infinity, minHeight: 120, alignment: .center)
            }
            HStack {
                Spacer()
                Button(texts.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(texts.addPrompt) { add() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(chosen == nil || isOnPage || pageIsFull || !site.isValid)
            }
        }
        .padding(20)
        .frame(width: 440)
        .onAppear { loader.load() }
        .onChange(of: menuIndex) {
            commandIndex = nil
            subIndex = nil
            followSelection()
        }
        .onChange(of: commandIndex) {
            subIndex = nil
            followSelection()
        }
        .onChange(of: subIndex) { followSelection() }
    }

    private struct Entry {
        let index: Int
        let label: String
    }

    /// Die Einträge eines Menüs ohne Trennlinien; das Kürzel steht dahinter.
    private func entries(of node: MenuNode?) -> [Entry] {
        guard let node else { return [] }
        return node.children.enumerated().compactMap { index, child in
            guard !child.title.isEmpty else { return nil }
            let shortcut = child.shortcut.map { "     " + texts.notation(for: $0) } ?? ""
            return Entry(index: index, label: child.title + shortcut)
        }
    }

    /// Der Name folgt dem gewählten Befehl, bis er von Hand geändert wird.
    private func followSelection() {
        if !nameIsOwn || name.isEmpty {
            name = chosen?.title ?? ""
            nameIsOwn = false
        }
    }

    private func add() {
        guard let chosen else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        // Gleich dem Befehl: kein eigener Titel, die Kachel heißt von selbst so.
        let title = trimmed.isEmpty || trimmed == chosen.title ? nil : trimmed
        if onAdd(chosen.path, title, symbol, site.host) { dismiss() }
    }
}
