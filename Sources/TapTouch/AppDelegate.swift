import AppKit
import ApplicationServices
import TapTouchCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let modeKey = "surfaceMode"

    let reader = HIDTouchReader()
    let pointer = SystemPointer()
    private(set) lazy var controller: SurfaceController = {
        let saved = UserDefaults.standard.string(forKey: Self.modeKey).flatMap(SurfaceMode.init(rawValue:))
        // Tastenwiederholung im Tempo der Systemeinstellung.
        var keyboardConfig = KeyboardConfig()
        keyboardConfig.repeatDelay = NSEvent.keyRepeatDelay
        keyboardConfig.repeatInterval = NSEvent.keyRepeatInterval
        return SurfaceController(environment: pointer, mode: saved ?? .touchpad, keyboardConfig: keyboardConfig)
    }()

    private var statusMenu: StatusMenu!
    private let controlStore = ControlConfigStore()
    private let shortcutLibrary = ShortcutLibrary()
    private lazy var dashStore = DashStore(library: shortcutLibrary)
    /// Erst beim ersten Öffnen angelegt.
    private var settings: SettingsWindowController?
    /// Ob Dash und das Fenster zuletzt zu sehen waren, um den Moment des Erscheinens zu erkennen.
    private var shortcutsWereNeeded = (dash: false, window: false)
    private var surface: SurfaceWindowController!
    private lazy var fence = PointerFence(tapBounds: { [weak self] in self?.pointer.tapDisplayBounds },
                                          screens: { [weak self] in self?.pointer.pointerScreens ?? [] })
    private let sessionLock = SessionLock()
    private var lastLockCheck: TimeInterval = 0
    private var tickTimer: Timer?
    private var fingersWereDown = false
    private var signalSources: [DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusMenu = StatusMenu(reader: reader, pointer: pointer, controller: controller)
        statusMenu.onSettingsChange = { [weak self] in self?.refreshSurface() }
        // Belegung der Steuerung aus der Einstellungsdatei; Änderungen wirken ohne Neustart.
        controlStore.start()
        pointer.controlRunner.config = controlStore.config
        surface = SurfaceWindowController(controller: controller, runner: pointer.controlRunner, dashStore: dashStore)
        pointer.onDashTile = { [weak self] index in self?.surface.triggerDashTile(index) }
        dashStore.observe { [weak self] in self?.refreshSurface() }
        shortcutLibrary.refresh()
        controlStore.onChange = { [weak self] in
            guard let self else { return }
            self.pointer.controlRunner.config = self.controlStore.config
            self.surface.reloadTiles()
            self.refreshReorder()
        }
        pointer.controlRunner.isLocked = { [weak self] in self?.sessionLock.isLocked() ?? true }
        // Die aktuelle Webseite wird nur nachgefragt, solange die Steuerung am Tap zu sehen ist.
        pointer.controlRunner.mayWatchSite = { [weak self] in
            guard let self else { return false }
            return self.controller.isEnabled && self.reader.isConnected && !self.controller.isLocked
                && self.controller.effectiveMode == .keys && self.pointer.tapDisplayBounds != nil
        }
        pointer.controlRunner.onPageChange = { [weak self] in
            self?.surface.reloadTiles()
            self?.refreshReorder()
        }
        refreshReorder()
        pointer.controlRunner.onTileMoved = { [weak self] from, to in self?.moveControlTile(from: from, to: to) }
        pointer.onDashTileMoved = { [weak self] from, to in
            guard let self else { return }
            var selection = self.dashStore.selection
            selection.move(from: from, to: to, in: self.shortcutLibrary.available)
            self.dashStore.selection = selection
        }
        statusMenu.controlStore = controlStore
        statusMenu.controlRunner = pointer.controlRunner
        statusMenu.shortcutLibrary = shortcutLibrary
        statusMenu.onOpenSettings = { [weak self] in self?.showSettings() }
        pointer.controlRunner.resolveShortcutName = { [weak self] name in
            let matches = self?.shortcutLibrary.available.filter { $0.name == name } ?? []
            return matches.count == 1 ? matches[0].id : nil
        }

        // Fragt beim ersten Start nach der Freigabe „Bedienungshilfen“.
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)

        controller.onChange = { [weak self] in
            guard let self else { return }
            UserDefaults.standard.set(self.controller.mode.rawValue, forKey: Self.modeKey)
            self.refreshSurface()
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            // Bildschirm weg, verschoben oder gespiegelt: laufende Berührung sofort abbrechen,
            // nicht erst beim nächsten Paket.
            let before = self.pointer.tapDisplayBounds
            let screensBefore = self.pointer.pointerScreens
            self.pointer.refreshDisplay()
            if self.pointer.tapDisplayBounds != before || self.pointer.pointerScreens != screensBefore {
                self.controller.cancel()
            }
            self.refreshSurface()
        }

        reader.onContacts = { [weak self] contacts in
            guard let self else { return }
            // Zu Beginn jeder Berührung frisch nachsehen, falls die Änderungs-Meldung noch aussteht.
            if !contacts.isEmpty, !self.fingersWereDown {
                self.pointer.refreshDisplay()
                // Auch die Sperre frisch abfragen, nicht nur auf ihre Meldung vertrauen.
                self.refreshLock(force: true)
            } else if !contacts.isEmpty {
                // Ein Finger, der schon aufliegt, wenn die Sperre kommt.
                self.refreshLock(force: false)
            }
            self.fingersWereDown = !contacts.isEmpty
            self.controller.handle(contacts: contacts, time: ProcessInfo.processInfo.systemUptime)
            self.updateTickTimer()
        }
        reader.onConnectionChange = { [weak self] connected in
            guard let self else { return }
            if !connected {
                self.controller.deviceDisconnected()
                self.fingersWereDown = false
            }
            self.refreshSurface()
        }
        // Am Sperrbildschirm löst das Tap nichts aus.
        sessionLock.onChange = { [weak self] in self?.refreshLock(force: true) }
        refreshLock(force: true)
        installSignalHandlers()
        reader.start()
        refreshSurface()
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.cancel()
    }

    /// Oberfläche und Menü-Symbol an den aktuellen Stand anpassen.
    private func refreshSurface() {
        let active = controller.isEnabled && reader.isConnected
        surface.refresh(tapDisplay: pointer.displayState, enabled: active)
        fence.isActive = active && pointer.tapDisplayBounds != nil && controller.effectiveMode != .screen
        statusMenu.refreshIcon()
        updateShortcutPolling()
    }

    /// Verschieben am Tap geht nur, wenn sich die Datei auch schreiben lässt, und nicht auf der
    /// Seite eines Programms.
    private func refreshReorder() {
        let runner = pointer.controlRunner
        controller.setControlReorderEnabled(controlStore.document != nil
            && runner.pages.openTile(in: runner.config.tiles) == nil)
    }

    /// Eine Kachel der Steuerung wurde am Tap verschoben: in die Einstellungsdatei schreiben.
    private func moveControlTile(from: Int, to: Int) {
        let runner = pointer.controlRunner
        // Nur auf dem Stand verschieben, der gerade zu sehen ist.
        guard var document = controlStore.document, document.tiles == runner.config.tiles else {
            runner.fail(tile: from, reason: texts.moveNotPossible)
            return
        }
        document.move(from: from, to: to)
        if let problem = controlStore.save(document) {
            runner.fail(tile: from, reason: problem)
        }
    }

    private func showSettings() {
        if settings == nil {
            let created = SettingsWindowController(controlStore: controlStore, dashStore: dashStore, pointer: pointer)
            created.onVisibilityChange = { [weak self] in self?.updateShortcutPolling() }
            settings = created
        }
        settings?.show()
    }

    /// Solange Dash zu sehen oder das Einstellungsfenster offen ist, die Kurzbefehle regelmäßig
    /// neu abfragen, und sofort, wenn eines von beiden erscheint.
    private func updateShortcutPolling() {
        let dashVisible = controller.isEnabled && reader.isConnected && pointer.tapDisplayBounds != nil
            && controller.effectiveMode == .dashboards
        let windowOpen = settings?.isOpen ?? false
        let appeared = (dashVisible && !shortcutsWereNeeded.dash) || (windowOpen && !shortcutsWereNeeded.window)
        shortcutsWereNeeded = (dashVisible, windowOpen)
        shortcutLibrary.setPolling(dashVisible || windowOpen)
        if appeared { shortcutLibrary.refresh() }
    }

    /// Fragt die Sperre ab; ohne `force` höchstens viermal je Sekunde.
    private func refreshLock(force: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        guard force || now - lastLockCheck >= 0.25 else { return }
        lastLockCheck = now
        controller.isLocked = sessionLock.isLocked()
        // Tasten, die noch auf ihr Programm warten, gehen nach dem Sperren nicht mehr raus.
        if controller.isLocked { pointer.controlRunner.cancelPendingKeys() }
    }

    /// `kill` und Ctrl+C laufen nicht über `applicationWillTerminate`. Ohne dies bliebe eine
    /// gerade gedrückte Taste systemweit hängen. (Absturz und SIGKILL lassen sich nicht abfangen.)
    private func installSignalHandlers() {
        for number in [SIGTERM, SIGINT] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { [weak self] in
                self?.controller.cancel()
                NSApp.terminate(nil)
            }
            source.resume()
            signalSources.append(source)
        }
    }

    /// Die Ansicht „Desktop“ braucht Zeit-Ticks für langes Drücken und das Ende einer Folge.
    private func updateTickTimer() {
        guard controller.needsTicks, tickTimer == nil else { return }
        let timer = Timer(timeInterval: 0.02, repeats: true) { [weak self] timer in
            guard let self else { return timer.invalidate() }
            // Auch eine laufende Tastenwiederholung endet, wenn die Sperre kommt.
            self.refreshLock(force: false)
            self.controller.tick(time: ProcessInfo.processInfo.systemUptime)
            if !self.controller.needsTicks {
                timer.invalidate()
                self.tickTimer = nil
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }
}
