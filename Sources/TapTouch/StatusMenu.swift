import AppKit
import IOKit
import ServiceManagement
import TapTouchCore

/// Symbol in der Menüleiste samt Menü und Einstellungen.
final class StatusMenu: NSObject, NSMenuDelegate {
    enum Key {
        static let enabled = "enabled"
        static let returnsPointer = "returnsPointer"
        static let manualDisplayUUID = "manualDisplayUUID"
    }

    private let reader: HIDTouchReader
    private let pointer: SystemPointer
    private let controller: SurfaceController
    private var pipeline: TouchPipeline { controller.screenPipeline }
    /// Eine Einstellung wurde geändert.
    var onSettingsChange: (() -> Void)?
    /// Einstellungsdatei und Ausführung der Steuerung; für die Menüpunkte dazu.
    var controlStore: ControlConfigStore?
    var controlRunner: ControlRunner?
    var shortcutLibrary: ShortcutLibrary?
    var onOpenSettings: (() -> Void)?
    private let defaults = UserDefaults.standard
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var refreshTimer: Timer?

    init(reader: HIDTouchReader, pointer: SystemPointer, controller: SurfaceController) {
        self.reader = reader
        self.pointer = pointer
        self.controller = controller
        super.init()

        defaults.register(defaults: [Key.enabled: true, Key.returnsPointer: true])
        controller.isEnabled = defaults.bool(forKey: Key.enabled)
        pipeline.returnsPointer = defaults.bool(forKey: Key.returnsPointer)

        statusItem.button?.image = NSImage(systemSymbolName: "hand.tap", accessibilityDescription: "TapTouch")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        // Die Freigabe „Bedienungshilfen“ meldet keine Änderung; deshalb gelegentlich nachsehen.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.refreshIcon() }
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
        refreshIcon()
    }

    var status: AppStatus {
        let display: TapDisplayAvailability
        switch pointer.displayState {
        case .notFound: display = .notFound
        case .mirrored: display = .mirrored
        case .found: display = .found
        }
        return AppStatus.resolve(inputMonitoringDenied: reader.openResult == kIOReturnNotPermitted,
                                 tapConnected: reader.isConnected,
                                 display: display,
                                 accessibilityTrusted: pointer.isTrusted,
                                 enabled: controller.isEnabled)
    }

    /// Abgeblendet, solange Touch nicht aktiv ist.
    func refreshIcon() {
        statusItem.button?.appearsDisabled = status != .active
    }

    // MARK: Menü

    func menuNeedsUpdate(_ menu: NSMenu) {
        pointer.refreshDisplay()
        refreshIcon()
        menu.removeAllItems()

        let current = status
        switch current {
        case .accessibilityMissing:
            menu.addItem(item(texts.title(for: current), #selector(openAccessibilitySettings)))
        case .inputMonitoringMissing:
            menu.addItem(item(texts.title(for: current), #selector(openInputMonitoringSettings)))
        default:
            let line = NSMenuItem(title: texts.title(for: current), action: nil, keyEquivalent: "")
            line.isEnabled = false
            menu.addItem(line)
        }
        menu.addItem(.separator())

        if controller.mode == .screen {
            menu.addItem(item("Oberfläche zeigen", #selector(showSurface)))
        }
        menu.addItem(item("Touch einschalten", #selector(toggleEnabled), checked: controller.isEnabled))
        menu.addItem(item("Zeiger springt zurück", #selector(toggleReturnsPointer), checked: pipeline.returnsPointer))

        if !DisplayFinder.autoDetected() {
            let chooser = NSMenuItem(title: "Bildschirm wählen", action: nil, keyEquivalent: "")
            let submenu = NSMenu()
            let chosen = defaults.string(forKey: Key.manualDisplayUUID)
            for display in DisplayFinder.externalDisplays() {
                let entry = item(display.name, #selector(chooseDisplay(_:)), checked: display.uuid == chosen)
                entry.representedObject = display.uuid
                submenu.addItem(entry)
            }
            if submenu.items.isEmpty {
                let none = NSMenuItem(title: "Kein externer Bildschirm", action: nil, keyEquivalent: "")
                none.isEnabled = false
                submenu.addItem(none)
            }
            chooser.submenu = submenu
            menu.addItem(chooser)
        }

        if let store = controlStore {
            menu.addItem(.separator())
            let settingsItem = item("Einstellungen …", #selector(openSettings))
            settingsItem.keyEquivalent = ","
            menu.addItem(settingsItem)
            menu.addItem(item("Steuerung bearbeiten", #selector(editControls)))
            menu.addItem(item("Steuerung neu laden", #selector(reloadControls)))
            var notes = store.problems
            if let error = shortcutLibrary?.lastError { notes.append(error) }
            if let error = controlRunner?.lastError { notes.append("Letzter Fehler: \(error)") }
            for note in notes {
                let line = NSMenuItem(title: note, action: nil, keyEquivalent: "")
                line.isEnabled = false
                menu.addItem(line)
            }
            menu.addItem(.separator())
        }
        menu.addItem(item("Bei Anmeldung starten", #selector(toggleLaunchAtLogin),
                          checked: SMAppService.mainApp.status == .enabled))
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "TapTouch beenden", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
    }

    private func item(_ title: String, _ action: Selector, checked: Bool = false) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.state = checked ? .on : .off
        return item
    }

    // MARK: Aktionen

    @objc private func toggleEnabled() {
        controller.isEnabled.toggle()
        defaults.set(controller.isEnabled, forKey: Key.enabled)
        refreshIcon()
        onSettingsChange?()
    }

    @objc private func showSurface() {
        controller.showSurface()
    }

    @objc private func toggleReturnsPointer() {
        pipeline.returnsPointer.toggle()
        defaults.set(pipeline.returnsPointer, forKey: Key.returnsPointer)
    }

    @objc private func chooseDisplay(_ sender: NSMenuItem) {
        defaults.set(sender.representedObject as? String, forKey: Key.manualDisplayUUID)
        pointer.refreshDisplay()
        refreshIcon()
        onSettingsChange?()
    }

    @objc private func openSettings() {
        onOpenSettings?()
    }

    @objc private func editControls() {
        guard let url = controlStore?.fileURL else { return }
        // Im Texteditor öffnen, nicht in dem Programm, das sonst für .json zuständig ist.
        let editor = URL(fileURLWithPath: "/System/Applications/TextEdit.app")
        NSWorkspace.shared.open([url], withApplicationAt: editor, configuration: NSWorkspace.OpenConfiguration())
    }

    @objc private func reloadControls() {
        controlStore?.reload()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "„Bei Anmeldung starten“ ließ sich nicht ändern"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    @objc private func openAccessibilitySettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    @objc private func openInputMonitoringSettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
    }

    private func open(_ string: String) {
        if let url = URL(string: string) { NSWorkspace.shared.open(url) }
    }
}
