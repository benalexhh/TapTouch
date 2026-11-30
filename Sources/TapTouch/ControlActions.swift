import AppKit
import TapTouchCore

/// Führt aus, was die Steuerung auslöst.
final class ControlRunner {
    let volume = VolumeControl()
    /// Die aktuelle Belegung der Kacheln.
    var config: ControlConfig = .default {
        didSet {
            // Die Kachel der offenen Seite ist weg oder hat keine Kürzel mehr: Seite schließen.
            if pages.sync(with: config.tiles) { cancelPendingKeys() }
            refreshSiteWatch()
        }
    }
    /// Die Webseite, die im Programm der offenen Seite gerade der aktive Tab ist; `nil`, wenn
    /// keine Seite offen ist oder sich keine Adresse lesen lässt.
    private(set) var currentSite: String?
    /// `false`: Die Steuerung ist am Tap gerade nicht zu sehen; dann wird nicht nachgefragt.
    var mayWatchSite: (() -> Bool)?
    private var siteTimer: Timer?
    private var siteObserver: NSObjectProtocol?
    private var siteReadRunning = false
    /// Die Webseite der Kachel, deren Aktion gerade auf ihr Programm wartet.
    private var waitingSite: String?

    /// So viele Plätze zeigt das Raster der Steuerung gerade.
    var slotCount: Int { pages.slotCount(in: config.tiles, site: currentSite) }

    /// Die Stellen der Kacheln, die auf der offenen Programm-Seite gerade zu sehen sind.
    var visibleShortcutIndices: [Int] {
        guard let open = pages.openTile(in: config.tiles) else { return [] }
        return PageView.visible(config.tiles[open].shortcuts, onSite: currentSite)
    }
    /// Welche Seite die Steuerung zeigt: die normalen Kacheln oder die Kürzel eines Programms.
    private(set) var pages = ControlPages()
    /// Eine Programm-Seite wurde geöffnet oder mit „Zurück“ verlassen.
    var onPageChange: (() -> Void)?
    /// Hält Tasten zurück, bis ihr Programm vorn ist.
    private var gate = AppKeyGate()
    private var gateTimer: Timer?
    private var activationObserver: NSObjectProtocol?
    /// Fragt die Sperre frisch ab. Wartende Tasten dürfen sich nicht nur auf die Meldung der
    /// Sperre verlassen: Solange sie warten, liegt kein Finger auf dem Tap, der sie auffrischt.
    var isLocked: (() -> Bool)?
    /// Der Platz der Kachel, deren Tasten gerade warten; für die Rückmeldung.
    private var waitingSlot: Int?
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
            // Auf einer Programm-Seite gibt es kein Verschieben.
            guard pages.openTile(in: config.tiles) == nil else { return }
            onTileMoved?(from, to)
        case .tileTriggered(let slot):
            trigger(slot: slot)
        }
    }

    /// Ein Platz im Raster wurde getippt. Was dort liegt, hängt von der offenen Seite ab.
    private func trigger(slot: Int) {
        guard let tap = pages.tap(slot: slot, in: config.tiles, site: currentSite) else { return }
        switch tap {
        case .tile(let index):
            let tile = config.tiles[index]
            let shown = pages
            run(tile.action) { [weak self] error in
                guard let self else { return }
                if let error { self.lastError = texts.tileError(title: displayTitle(tile), reason: error) }
                // Die Rückmeldung gehört zu dem Platz auf der Seite, die beim Tippen zu sehen war.
                if self.pages == shown { self.onFeedback?(slot, error) }
            }
        case .openPage(let index, let bundleID):
            let tile = config.tiles[index]
            guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil else {
                let reason = texts.appNotInstalled(bundleID)
                lastError = texts.tileError(title: displayTitle(tile), reason: reason)
                onFeedback?(slot, reason)
                return
            }
            run(tile.action) { [weak self] error in
                // Die Seite ist schon zu sehen: Der Grund steht nur im Menü.
                if let error { self?.lastError = texts.tileError(title: displayTitle(tile), reason: error) }
            }
            pages.open(bundleID: bundleID)
            currentSite = nil
            onPageChange?()
            refreshSiteWatch()
        case .back:
            cancelPendingKeys()
            pages.close()
            onPageChange?()
            refreshSiteWatch()
        case .shortcut(let bundleID, let index, let action):
            // Ein Menübefehl ist noch unterwegs: Weitere Tipps auf der Seite tun solange nichts.
            guard !menuBusy, let open = pages.openTile(in: config.tiles),
                  config.tiles[open].shortcuts.indices.contains(index) else { return }
            let site = config.tiles[open].shortcuts[index].site
            let frontmost = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
            switch gate.request(action, for: bundleID, token: slot, frontmost: frontmost,
                                time: ProcessInfo.processInfo.systemUptime, isLocked: isLocked?() ?? false) {
            case .send(let action):
                performPageAction(action, slot: slot, activated: false, site: site)
            case .activate:
                waitingSite = site
                bringForward(bundleID, slot: slot)
            case .ignore:
                break
            }
        }
    }

    // MARK: Kürzel einer Programm-Seite

    /// Verwirft Tasten, die noch auf ihr Programm warten (Sperre, Zurück, Seite geschlossen).
    func cancelPendingKeys() {
        // Auch ein Menübefehl, der gerade gesucht wird, gilt damit nicht mehr.
        pages.invalidatePending()
        gate.cancel()
        waitingSlot = nil
        stopWaiting()
    }

    /// Der Name der Kachel auf diesem Platz der offenen Seite, für Fehlermeldungen.
    private func pageTitle(slot: Int) -> String {
        guard let open = pages.openTile(in: config.tiles) else { return "" }
        let shortcuts = config.tiles[open].shortcuts
        let visible = PageView.visible(shortcuts, onSite: currentSite)
        return visible.indices.contains(slot - 1) ? displayTitle(shortcuts[visible[slot - 1]]) : displayTitle(config.tiles[open])
    }

    /// Das Programm ist vorn. Eine Kachel mit Webseite prüft jetzt frisch, ob diese noch offen
    /// ist und ob der Cursor in einem Textfeld des Programms steht; erst dann geschieht etwas.
    /// `activated`: Das Programm musste erst nach vorn geholt werden.
    private func performPageAction(_ action: TileAction, slot: Int, activated: Bool, site: String?) {
        guard let site else { return performChecked(action, slot: slot, activated: activated) }
        guard let open = pages.openTile(in: config.tiles), case .app(let bundleID) = config.tiles[open].action,
              !menuBusy else { return }
        menuBusy = true
        let shown = pages
        // Buchstabentasten landen in einem Textfeld als Text; Kürzel mit ⌘ oder ⌃ nicht.
        var typesText = false
        if case .keys(let combo) = action {
            typesText = !combo.modifiers.contains(.command) && !combo.modifiers.contains(.control)
        }
        menuQueue.async { [weak self] in
            let host = SiteReader.currentHost(bundleID: bundleID)
            let isOnSite = host.map { PageView.matches(host: $0, site: site) } ?? false
            let cursorInField = isOnSite && typesText && SiteReader.cursorIsInTextField(bundleID: bundleID)
            DispatchQueue.main.async {
                guard let self, self.menuMayProceed(shown: shown) else { return }
                self.menuBusy = false
                guard isOnSite else {
                    // Die Webseite ist nicht mehr offen: nichts schicken, die Seite nachführen.
                    self.updateSite(host)
                    return
                }
                if cursorInField {
                    let name = appDisplayName(bundleID: bundleID) ?? bundleID
                    return self.failKeys(slot: slot, reason: texts.cursorInTextField(name))
                }
                self.performChecked(action, slot: slot, activated: activated)
            }
        }
    }

    // MARK: Aktuelle Webseite

    /// Schaltet das regelmäßige Nachfragen an oder ab: Es läuft nur, solange eine Seite offen
    /// ist, die Kacheln mit Webseite hat.
    private func refreshSiteWatch() {
        let needsWatch: Bool
        if let open = pages.openTile(in: config.tiles) {
            needsWatch = PageView.hasSiteTiles(config.tiles[open].shortcuts)
        } else {
            needsWatch = false
        }
        guard needsWatch else {
            siteTimer?.invalidate()
            siteTimer = nil
            if let siteObserver { NSWorkspace.shared.notificationCenter.removeObserver(siteObserver) }
            siteObserver = nil
            currentSite = nil
            return
        }
        if siteTimer == nil {
            siteTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.readSite() }
            // Kommt ein Programm nach vorn, hat sich vielleicht gerade die Webseite geändert.
            siteObserver = NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
            ) { [weak self] _ in self?.readSite() }
        }
        readSite()
    }

    /// Fragt die aktuelle Webseite im Hintergrund ab; nie zwei Abfragen zugleich.
    private func readSite() {
        guard !siteReadRunning, mayWatchSite?() != false, let open = pages.openTile(in: config.tiles),
              case .app(let bundleID) = config.tiles[open].action else { return }
        siteReadRunning = true
        let shown = pages
        menuQueue.async { [weak self] in
            let host = SiteReader.currentHost(bundleID: bundleID)
            DispatchQueue.main.async {
                guard let self else { return }
                self.siteReadRunning = false
                // Seite inzwischen gewechselt oder etwas verworfen: Der nächste Takt fragt neu.
                guard self.pages == shown else { return }
                self.updateSite(host)
            }
        }
    }

    /// Merkt sich die aktuelle Webseite. Neu gezeichnet wird nur, wenn dadurch andere Kacheln
    /// zu sehen sind; dann gilt auch nichts mehr, was auf der Seite noch unterwegs war.
    private func updateSite(_ host: String?) {
        guard let open = pages.openTile(in: config.tiles) else {
            currentSite = nil
            return
        }
        let shortcuts = config.tiles[open].shortcuts
        let changesView = PageView.visible(shortcuts, onSite: host) != PageView.visible(shortcuts, onSite: currentSite)
        currentSite = host
        if changesView {
            cancelPendingKeys()
            onPageChange?()
        }
    }

    /// Tasten schicken oder Menübefehl auslösen.
    private func performChecked(_ action: TileAction, slot: Int, activated: Bool) {
        switch action {
        case .keys(let combo):
            sendKeys(combo, slot: slot)
        case .menu(let path):
            guard let open = pages.openTile(in: config.tiles), case .app(let bundleID) = config.tiles[open].action,
                  !menuBusy else { return }
            menuBusy = true
            let deadline = ProcessInfo.processInfo.systemUptime + (activated ? Self.menuRetryTime : 0)
            findAndPress(path, bundleID: bundleID, slot: slot, shown: pages, deadline: deadline)
        case .app, .shortcut, .address:
            break
        }
    }

    // MARK: Menübefehle

    /// Anfragen an fremde Programme laufen hier, damit die Oberfläche nie auf sie wartet.
    private let menuQueue = DispatchQueue(label: "local.TapTouch.menus")
    /// Ein Menübefehl wird gerade gesucht oder ausgelöst.
    private var menuBusy = false
    /// So lange wird nach einem Befehl gesucht, wenn sein Programm erst nach vorn geholt wurde:
    /// Ein gerade gestartetes Programm hat seine Menüs nicht sofort.
    private static let menuRetryTime: TimeInterval = 3
    private static let menuRetryInterval: TimeInterval = 0.25

    /// Die Seite ist noch dieselbe und der Mac nicht gesperrt: Nur dann darf noch etwas geschehen.
    private func menuMayProceed(shown: ControlPages) -> Bool {
        guard pages == shown, isLocked?() != true else {
            menuBusy = false
            return false
        }
        return true
    }

    private func finishMenu(slot: Int, error: String?) {
        menuBusy = false
        if let error {
            failKeys(slot: slot, reason: error)
        } else {
            onFeedback?(slot, nil)
        }
    }

    private func menuError(_ failure: MenuReader.Failure, bundleID: String) -> String {
        let name = appDisplayName(bundleID: bundleID) ?? bundleID
        switch failure {
        case .notRunning: return texts.appNotRunning(name)
        case .notTrusted: return texts.title(for: AppStatus.accessibilityMissing)
        case .noAnswer: return texts.appNotResponding(name)
        }
    }

    /// Sucht den Befehl in den Menüs des Programms und löst ihn aus; sonst Ersatz-Kürzel oder rot.
    private func findAndPress(_ path: MenuPath, bundleID: String, slot: Int, shown: ControlPages, deadline: TimeInterval) {
        menuQueue.async { [weak self] in
            let read = MenuReader.read(bundleID: bundleID)
            DispatchQueue.main.async {
                guard let self, self.menuMayProceed(shown: shown) else { return }
                let canRetry = ProcessInfo.processInfo.systemUptime < deadline
                func retry() {
                    DispatchQueue.main.asyncAfter(deadline: .now() + Self.menuRetryInterval) { [weak self] in
                        guard let self, self.menuMayProceed(shown: shown) else { return }
                        self.findAndPress(path, bundleID: bundleID, slot: slot, shown: shown, deadline: deadline)
                    }
                }
                let menus: [MenuNode]
                switch read {
                case .success(let read): menus = read
                case .failure(let failure):
                    // Ein gerade gestartetes Programm ist vielleicht noch nicht so weit.
                    if canRetry, failure != .notTrusted { return retry() }
                    return self.finishMenu(slot: slot, error: self.menuError(failure, bundleID: bundleID))
                }
                let name = path.names.last ?? ""
                // Das Ersatz-Kürzel ginge an das vorderste Programm: Das muss noch das der Kachel sein.
                let frontmost = NSWorkspace.shared.frontmostApplication?.bundleIdentifier?.lowercased()
                guard let outcome = MenuCommand.decide(MenuCommand.find(path, in: menus), fallback: path.fallback,
                                                       canRetry: canRetry,
                                                       appIsInFront: frontmost == bundleID.lowercased()) else {
                    return retry()
                }
                switch outcome {
                case .unavailable:
                    self.finishMenu(slot: slot, error: texts.commandUnavailable(name))
                case .notFound:
                    self.finishMenu(slot: slot, error: texts.commandNotFound(name))
                case .notInFront:
                    self.finishMenu(slot: slot,
                                    error: texts.appNotInFront(appDisplayName(bundleID: bundleID) ?? bundleID))
                case .sendKeys(let combo):
                    self.menuBusy = false
                    self.sendKeys(combo, slot: slot)
                case .press(let indexPath):
                    // Der Name, unter dem der Befehl gerade im Menü steht (er kann ein weiterer sein).
                    var level = menus
                    var title = ""
                    for index in indexPath where level.indices.contains(index) {
                        title = level[index].title
                        level = level[index].children
                    }
                    let expected = title
                    self.menuQueue.async { [weak self] in
                        let pressed = MenuReader.press(indexPath, expectedTitle: expected, bundleID: bundleID)
                        DispatchQueue.main.async {
                            guard let self else { return }
                            // Die Seite hat inzwischen gewechselt: Die Rückmeldung hätte keinen Platz mehr.
                            guard self.pages == shown else {
                                self.menuBusy = false
                                return
                            }
                            switch pressed {
                            case .success: self.finishMenu(slot: slot, error: nil)
                            case .failure(let failure):
                                self.finishMenu(slot: slot, error: self.menuError(failure, bundleID: bundleID))
                            }
                        }
                    }
                }
            }
        }
    }

    private func sendKeys(_ combo: KeyCombo, slot: Int) {
        run(.keys(combo)) { [weak self] error in
            guard let self else { return }
            if let error { self.lastError = texts.tileError(title: self.pageTitle(slot: slot), reason: error) }
            self.onFeedback?(slot, error)
        }
    }

    private func failKeys(slot: Int, reason: String) {
        lastError = texts.tileError(title: pageTitle(slot: slot), reason: reason)
        onFeedback?(slot, reason)
    }

    /// Holt das Programm nach vorn (startet es, wenn nötig) und wartet, bis es vorn ist.
    private func bringForward(_ bundleID: String, slot: Int) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            gate.cancel()
            return failKeys(slot: slot, reason: texts.appNotInstalled(bundleID))
        }
        waitingSlot = slot
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, _ in }
        guard gateTimer == nil else { return }
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.checkGate() }
        gateTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.checkGate() }
    }

    private func checkGate() {
        let result = gate.update(frontmost: NSWorkspace.shared.frontmostApplication?.bundleIdentifier,
                                 time: ProcessInfo.processInfo.systemUptime, isLocked: isLocked?() ?? false)
        if !gate.isWaiting { stopWaiting() }
        if let expired = result.expired {
            let name = appDisplayName(bundleID: expired.bundleID) ?? expired.bundleID
            failKeys(slot: expired.token, reason: texts.appNotInFront(name))
        }
        if let action = result.send, let slot = waitingSlot {
            performPageAction(action, slot: slot, activated: result.activated, site: waitingSite)
        }
        if !gate.isWaiting { waitingSlot = nil }
    }

    private func stopWaiting() {
        gateTimer?.invalidate()
        gateTimer = nil
        if let activationObserver { NSWorkspace.shared.notificationCenter.removeObserver(activationObserver) }
        activationObserver = nil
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
            return texts.shortcutsCannotStart(error.localizedDescription)
        }
        if outcome.timedOut {
            return texts.shortcutTimedOut(name: name, minutes: Int(shortcutTimeout / 60))
        }
        guard outcome.status != 0 || outcome.crashed else { return nil }
        let firstLine = String(decoding: outcome.errorOutput, as: UTF8.self)
            .split(separator: "\n").first.map(String.init) ?? texts.errorStatus(Int(outcome.status))
        return texts.shortcutFailed(name: name, reason: firstLine)
    }

    /// Führt die Aktion aus, ohne die Oberfläche aufzuhalten. `completion` kommt auf dem
    /// Main-Thread mit `nil` bei Erfolg, sonst mit dem Grund.
    func run(_ action: TileAction, completion: @escaping (String?) -> Void) {
        switch action {
        case .app(let bundleID):
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
                return completion(texts.appNotInstalled(bundleID))
            }
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
                DispatchQueue.main.async { completion(error?.localizedDescription) }
            }
        case .keys(let combo):
            guard let keyCode = labels.keyCode(for: combo.key) else {
                return completion(texts.keyNotInLayout(combo.key))
            }
            KeySender.post(.down(keyCode: keyCode, modifiers: combo.modifiers, isRepeat: false))
            KeySender.post(.up(keyCode: keyCode, modifiers: combo.modifiers))
            completion(nil)

        case .menu:
            // Menübefehle gibt es nur auf Programm-Seiten; sie laufen über `performPageAction`.
            completion(nil)

        case .address(let text):
            guard let url = URL(string: text), url.scheme != nil, NSWorkspace.shared.open(url) else {
                return completion(texts.addressCannotOpen(text))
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
