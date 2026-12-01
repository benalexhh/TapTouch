/// Alle Texte, die TapTouch selbst zeigt, je einmal deutsch und englisch.
///
/// Jeder Text entsteht über `pick`, damit keine Fassung fehlen kann.
public struct Texts: Sendable {
    public let language: Language

    public init(language: Language) {
        self.language = language
    }

    func pick(_ german: String, _ english: String) -> String {
        switch language {
        case .german: german
        case .english: english
        }
    }
}

// MARK: Leiste und Statuszeile

extension Texts {
    public func title(for mode: SurfaceMode) -> String {
        switch mode {
        case .touchpad: pick("Touchpad", "Touchpad")
        case .keyboard: pick("Tastatur", "Keyboard")
        case .keys: pick("Steuerung", "Control")
        case .dashboards: pick("Kurzbefehle", "Shortcuts")
        case .screen: pick("Desktop", "Desktop")
        }
    }

    public func title(for status: AppStatus) -> String {
        switch status {
        case .inputMonitoringMissing:
            pick("Freigabe „Eingabeüberwachung“ fehlt", "\"Input Monitoring\" permission is missing")
        case .tapDisconnected: pick("Tap nicht angeschlossen", "Tap not connected")
        case .displayNotFound:
            pick("Tap-Bildschirm nicht gefunden – läuft DisplayLink Manager?",
                 "Tap display not found – is DisplayLink Manager running?")
        case .displayMirrored: pick("Tap-Bildschirm ist gespiegelt", "Tap display is mirrored")
        case .accessibilityMissing:
            pick("Freigabe „Bedienungshilfen“ fehlt", "\"Accessibility\" permission is missing")
        case .disabled: pick("Touch ausgeschaltet", "Touch off")
        case .active: pick("Touch aktiv", "Touch active")
        }
    }
}

// MARK: Probleme der Einstellungsdatei (Feldnamen werden unverändert zitiert)

extension Texts {
    func fileIsNotJSON(_ detail: String) -> String {
        pick("Die Datei ist kein gültiges JSON (\(detail)).", "The file is not valid JSON (\(detail)).")
    }
    var fileTopLevelIsNoObject: String {
        pick("Die oberste Ebene muss ein Objekt mit dem Eintrag „kacheln“ sein.",
             "The top level must be an object with the entry \"kacheln\".")
    }
    var fileHasNoTileList: String {
        pick("Der Eintrag „kacheln“ fehlt oder ist keine Liste.", "The entry \"kacheln\" is missing or not a list.")
    }
    func tileProblem(number: Int, reason: String) -> String {
        pick("Kachel \(number): \(reason)", "Tile \(number): \(reason)")
    }
    func noTileIsValid(_ firstProblem: String) -> String {
        pick("Keine Kachel ist gültig. \(firstProblem)", "No tile is valid. \(firstProblem)")
    }
    func tooManyTiles(limit: Int) -> String {
        pick("Mehr als \(limit) Kacheln: nur die ersten \(limit) werden gezeigt.",
             "More than \(limit) tiles: only the first \(limit) are shown.")
    }
    var tileIsNoObject: String { pick("Der Eintrag ist kein Objekt.", "The entry is not an object.") }
    var tileActionMissing: String { pick("„aktion“ fehlt oder ist leer.", "\"aktion\" is missing or empty.") }
    var tileValueMissing: String { pick("„wert“ fehlt oder ist kein Text.", "\"wert\" is missing or not text.") }
    func tileKeyComboUnreadable(_ value: String) -> String {
        pick("Tastenkürzel „\(value)“ ist nicht lesbar.", "Key combination \"\(value)\" cannot be read.")
    }
    func shortcutProblem(tile: Int, number: Int, reason: String) -> String {
        pick("Kachel \(tile), Kürzel \(number): \(reason)", "Tile \(tile), key combination \(number): \(reason)")
    }
    func pageActionNotAllowed(_ kind: String) -> String {
        pick("Aktion „\(kind)“ ist auf einer Programm-Seite nicht möglich, nur „tasten“ und „menü“.",
             "Action \"\(kind)\" is not possible on an app page, only \"tasten\" and \"menü\".")
    }
    func tooManyShortcuts(limit: Int) -> String {
        pick("Mehr als \(limit) Kürzel: nur die ersten \(limit) werden gezeigt.",
             "More than \(limit) key combinations: only the first \(limit) are shown.")
    }
    func siteUnreadable(_ value: String) -> String {
        pick("Seite „\(value)“ ist nicht lesbar.", "Site \"\(value)\" cannot be read.")
    }
    var siteNotText: String { pick("„seite“ ist kein Text.", "\"seite\" is not text.") }
    var menuValueNotAList: String {
        pick("„wert“ muss eine Liste aus zwei oder drei Namen sein.", "\"wert\" must be a list of two or three names.")
    }
    var alternatesNotAList: String {
        pick("„auch“ muss eine Liste von Namen sein.", "\"auch\" must be a list of names.")
    }
    var fallbackNotText: String { pick("„tasten“ ist kein Text.", "\"tasten\" is not text.") }
    func tooManyShortcutsForSite(_ site: String, limit: Int) -> String {
        pick("Mehr als \(limit) Kürzel für „\(site)“: nur die ersten werden gezeigt.",
             "More than \(limit) key combinations for \"\(site)\": only the first are shown.")
    }
    var shortcutsNotAList: String { pick("„kacheln“ ist keine Liste.", "\"kacheln\" is not a list.") }
    var shortcutsOnlyForApps: String {
        pick("„kacheln“ gibt es nur bei Programmen.", "\"kacheln\" is only possible for apps.")
    }
    func tileActionUnknown(_ kind: String) -> String {
        pick("Aktion „\(kind)“ ist unbekannt.", "Action \"\(kind)\" is unknown.")
    }
}

// MARK: Namen für Tastenkürzel

extension Texts {
    /// Der eingebaute Name eines bekannten Kürzels.
    public func name(for combo: KeyCombo) -> String? {
        switch (combo.modifiers, combo.key) {
        case ([.control], "up"): pick("Mission Control", "Mission Control")
        case ([], "f11"): pick("Schreibtisch zeigen", "Show Desktop")
        case ([.command, .shift], "3"): pick("Bildschirmfoto", "Screenshot")
        case ([.command, .shift], "4"): pick("Bildschirmfoto (Ausschnitt)", "Screenshot (Selection)")
        case ([.command, .shift], "5"): pick("Bildschirmfoto-Werkzeug", "Screenshot Tool")
        case ([.control, .command], "q"): pick("Bildschirm sperren", "Lock Screen")
        case ([.command], "space"): pick("Spotlight", "Spotlight")
        default: nil
        }
    }

    /// Das Kürzel in Mac-Schreibweise, z. B. `⌃⌘Q`.
    public func notation(for combo: KeyCombo) -> String {
        let order: [(KeyModifier, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        let modifiers = order.filter { combo.modifiers.contains($0.0) }.map(\.1).joined()
        return modifiers + keyName(combo.key)
    }

    /// Wie eine Taste in Mac-Schreibweise heißt: `space` → Leertaste, `up` → ↑, `j` → J.
    public func keyName(_ key: String) -> String {
        switch key {
        case "space": pick("Leertaste", "Space")
        case "return": "↩"
        case "tab": "⇥"
        case "delete": "⌫"
        case "esc": "esc"
        case "up": "↑"
        case "down": "↓"
        case "left": "←"
        case "right": "→"
        default:
            // „ß“ würde groß zu „SS“.
            key.uppercased().count == key.count ? key.uppercased() : key
        }
    }
}

// MARK: Menü, Einstellungsfenster und Meldungen der App

extension Texts {
    public var menuShowSurface: String { pick("Oberfläche zeigen", "Show Surface") }
    public var menuTouchOn: String { pick("Touch einschalten", "Enable Touch") }
    public var menuPointerReturns: String { pick("Zeiger springt zurück", "Return Pointer") }
    public var menuChooseDisplay: String { pick("Bildschirm wählen", "Choose Display") }
    public var menuNoExternalDisplay: String { pick("Kein externer Bildschirm", "No External Display") }
    public var menuSettings: String { pick("Einstellungen …", "Settings…") }
    public var menuEditControls: String { pick("Steuerung bearbeiten", "Edit Control") }
    public var menuReloadControls: String { pick("Steuerung neu laden", "Reload Control") }
    public func menuLastError(_ value: String) -> String {
        pick("Letzter Fehler: \(value)",
             "Last error: \(value)")
    }
    public var menuLaunchAtLogin: String { pick("Bei Anmeldung starten", "Open at Login") }
    public var menuQuit: String { pick("TapTouch beenden", "Quit TapTouch") }
    public var launchAtLoginFailed: String { pick("„Bei Anmeldung starten“ ließ sich nicht ändern", "\"Open at Login\" could not be changed") }
    public var settingsWindowTitle: String { pick("TapTouch – Einstellungen", "TapTouch Settings") }
    public var settingsFileUnreadableNow: String { pick("Die Einstellungsdatei lässt sich gerade nicht lesen.", "The settings file cannot be read right now.") }
    public var settingsFileChanged: String { pick("Die Datei wurde inzwischen geändert. Bitte noch einmal versuchen.", "The file has changed in the meantime. Please try again.") }
    public func appHasNoIdentifier(_ value: String) -> String {
        pick("„\(value)“ hat keine Kennung und lässt sich nicht hinzufügen.",
             "\"\(value)\" has no identifier and cannot be added.")
    }
    public func appAlreadyHasTile(_ value: String) -> String {
        pick("„\(value)“ hat schon eine Kachel.",
             "\"\(value)\" already has a tile.")
    }
    public func appDoesNotFit(_ value: String, limit: Int) -> String {
        pick("„\(value)“ passt nicht mehr: Die Steuerung fasst \(limit) Kacheln.",
             "\"\(value)\" doesn't fit: Control holds \(limit) tiles.")
    }
    public var settingsFileHasProblem: String { pick("Die Einstellungsdatei hat ein Problem. Bis es behoben ist, lässt sich hier nichts ändern.", "The settings file has a problem. Nothing can be changed here until it is fixed.") }
    public var removeTile: String { pick("Kachel entfernen", "Remove tile") }
    public var addApp: String { pick("Programm hinzufügen …", "Add App…") }
    public func controlsCapacity(_ value: Int) -> String {
        pick("Die Steuerung fasst \(value) Kacheln.",
             "Control holds \(value) tiles.")
    }
    public var openFile: String { pick("Datei öffnen", "Open File") }
    public var controlsHint: String { pick("Kacheln lassen sich durch Ziehen umsortieren. Tastenkürzel, Adressen und Kurzbefehle trägst du in der Datei ein. Tastenkürzel je Programm stehen im Eintrag des Programms unter „kacheln“.", "Drag tiles to reorder them. Key combinations, addresses and shortcuts are entered in the file. Key combinations per app go in the app's entry under \"kacheln\".") }
    public var kindApp: String { pick("Programm", "App") }
    public var kindKeys: String { pick("Tastenkürzel", "Key combination") }
    public var kindShortcut: String { pick("Kurzbefehl", "Shortcut") }
    public var kindAddress: String { pick("Adresse", "Address") }
    public var addPrompt: String { pick("Hinzufügen", "Add") }
    public var addMessage: String { pick("Programme für die Steuerung auswählen", "Choose apps for Control") }
    public var noShortcutsYet: String { pick("Es gibt noch keine Kurzbefehle.", "There are no shortcuts yet.") }
    public var createShortcutHint: String { pick("Lege in der Kurzbefehle-App einen an; er erscheint dann hier.", "Create one in the Shortcuts app; it will then appear here.") }
    public var shortcutsLoading: String { pick("Die Kurzbefehle werden abgefragt …", "Loading shortcuts…") }
    public var openShortcutsApp: String { pick("Kurzbefehle öffnen", "Open Shortcuts") }
    public var sectionOnTap: String { pick("Auf dem Tap", "On the Tap") }
    public var nothingShownYet: String { pick("Noch nichts eingeblendet.", "Nothing shown yet.") }
    public var sectionHidden: String { pick("Ausgeblendet", "Hidden") }
    public func dashCapacity(_ value: Int) -> String {
        pick("Die Ansicht fasst \(value) Kurzbefehle.",
             "The view holds \(value) shortcuts.")
    }
    public var dashHint: String { pick("Eingeblendete Kurzbefehle lassen sich durch Ziehen umsortieren. Neue Kurzbefehle sind zunächst ausgeblendet.", "Drag shown shortcuts to reorder them. New shortcuts are hidden at first.") }
    public func tileError(title: String, reason: String) -> String {
        pick("„\(title)“: \(reason)",
             "\"\(title)\": \(reason)")
    }
    public func shortcutsCannotStart(_ value: String) -> String {
        pick("Kurzbefehle lassen sich nicht starten (\(value)).",
             "Shortcuts cannot be started (\(value)).")
    }
    public func shortcutTimedOut(name: String, minutes: Int) -> String {
        pick("Kurzbefehl „\(name)“: nach \(minutes) Minuten nicht fertig.",
             "Shortcut \"\(name)\": not finished after \(minutes) minutes.")
    }
    public func shortcutFailed(name: String, reason: String) -> String {
        pick("Kurzbefehl „\(name)“: \(reason)",
             "Shortcut \"\(name)\": \(reason)")
    }
    public func errorStatus(_ value: Int) -> String {
        pick("Fehler \(value)",
             "Error \(value)")
    }
    public func appNotInstalled(_ value: String) -> String {
        pick("App „\(value)“ ist nicht installiert.",
             "App \"\(value)\" is not installed.")
    }
    public func keyNotInLayout(_ value: String) -> String {
        pick("Taste „\(value)“ gibt es in der aktiven Belegung nicht.",
             "Key \"\(value)\" does not exist in the active keyboard layout.")
    }
    public func addressCannotOpen(_ value: String) -> String {
        pick("Adresse „\(value)“ lässt sich nicht öffnen.",
             "Address \"\(value)\" cannot be opened.")
    }
    public var moveNotPossible: String { pick("Verschieben nicht möglich: Die Einstellungsdatei hat sich geändert oder hat ein Problem.", "Cannot move: the settings file has changed or has a problem.") }
    public func shortcutsCannotBeListed(_ value: String) -> String {
        pick("Kurzbefehle lassen sich nicht abfragen: \(value)",
             "Shortcuts cannot be listed: \(value)")
    }
    public func noAnswer(seconds: Int) -> String {
        pick("keine Antwort nach \(seconds) Sekunden.",
             "no answer after \(seconds) seconds.")
    }
    public var commandCrashed: String { pick("Der Befehl ist abgestürzt.", "The command crashed.") }
    public func errorStatusSentence(_ value: Int) -> String {
        pick("Fehler \(value).",
             "Error \(value).")
    }
    public func fileCannotBeWritten(_ value: String) -> String {
        pick("Die Einstellungsdatei lässt sich nicht schreiben: \(value)",
             "The settings file cannot be written: \(value)")
    }
    public var fileMissing: String { pick("Einstellungsdatei nicht lesbar: Die Datei fehlt oder lässt sich nicht öffnen.", "Settings file not readable: the file is missing or cannot be opened.") }
    public func fileUnreadable(_ value: String) -> String {
        pick("Einstellungsdatei nicht lesbar: \(value)",
             "Settings file not readable: \(value)")
    }
    public var unknownError: String { pick("unbekannter Fehler", "unknown error") }
    public var noShortcutsShown: String { pick("Keine Kurzbefehle eingeblendet", "No shortcuts shown") }
    public var chooseInSettings: String { pick("Im Menü unter „Einstellungen“ auswählen.", "Choose them under \"Settings\" in the menu.") }

    // Programm-Seiten
    public func appNotInFront(_ name: String) -> String {
        pick("„\(name)“ ist nicht nach vorn gekommen.", "\"\(name)\" did not come to the front.")
    }
    public func kindAppWithShortcuts(_ count: Int) -> String {
        pick("Programm · \(count) Kürzel", "App · \(count) key combination\(count == 1 ? "" : "s")")
    }

    // Menübefehle
    public func commandUnavailable(_ name: String) -> String {
        pick("Befehl „\(name)“ ist gerade nicht verfügbar.", "Command \"\(name)\" is not available right now.")
    }
    public func commandNotFound(_ name: String) -> String {
        pick("Befehl „\(name)“ wurde im Menü nicht gefunden.", "Command \"\(name)\" was not found in the menu.")
    }
    public func appNotResponding(_ name: String) -> String {
        pick("„\(name)“ antwortet nicht.", "\"\(name)\" is not responding.")
    }
    public func appNotRunning(_ name: String) -> String {
        pick("„\(name)“ läuft nicht.", "\"\(name)\" is not running.")
    }

    // Seite eines Programms im Einstellungsfenster
    public var addMenuCommand: String { pick("Menübefehl hinzufügen …", "Add Menu Command…") }
    public var labelMenu: String { pick("Menü", "Menu") }
    public var labelCommand: String { pick("Befehl", "Command") }
    public var labelSubmenu: String { pick("Untermenü", "Submenu") }
    public var labelName: String { pick("Name", "Name") }
    public var labelSymbol: String { pick("Symbol", "Symbol") }
    public var noSymbol: String { pick("Kein Symbol", "No Symbol") }
    public var searchSymbols: String { pick("Symbol suchen", "Search symbols") }
    public var symbolName: String { pick("Symbolname", "Symbol name") }
    public var useSymbolName: String { pick("Übernehmen", "Use") }
    public var chooseMenu: String { pick("Menü wählen", "Choose a menu") }
    public var chooseCommand: String { pick("Befehl wählen", "Choose a command") }
    public func launchApp(_ name: String) -> String {
        pick("\(name) starten",
             "Launch \(name)")
    }
    public func menusNeedRunningApp(_ name: String) -> String {
        pick("„\(name)“ läuft nicht. Seine Menüs lassen sich nur lesen, wenn es läuft.",
             "\"\(name)\" is not running. Its menus can only be read while it is running.")
    }
    public var readingMenus: String { pick("Die Menüs werden gelesen …", "Reading menus…") }
    public var commandAlreadyOnPage: String { pick("Dieser Befehl liegt schon auf der Seite.", "This command is already on the page.") }
    public func pageCapacity(_ limit: Int) -> String {
        pick("Die Seite fasst \(limit) Kacheln.",
             "The page holds \(limit) tiles.")
    }
    public var editTile: String { pick("Bearbeiten", "Edit") }
    public var otherNames: String { pick("Weitere Namen", "Other Names") }
    public var otherNamesHint: String { pick("Manche Befehle heißen je nach Zustand anders. Wähle den anderen Namen, während das Programm ihn zeigt.", "Some commands change their name with their state. Choose the other name while the app shows it.") }
    public var chooseOtherName: String { pick("Weiteren Namen wählen", "Choose Another Name") }
    public var pageEmpty: String { pick("Noch keine Kacheln. Füge einen Menübefehl oder ein Tastenkürzel hinzu.", "No tiles yet. Add a menu command or a key combination.") }
    public var save: String { pick("Sichern", "Save") }
    public var cancel: String { pick("Abbrechen", "Cancel") }
    public var removeOtherName: String { pick("Namen entfernen", "Remove name") }

    // Seiten-Kacheln
    public func cursorInTextField(_ name: String) -> String {
        pick("Der Cursor steht in einem Eingabefeld von „\(name)“.", "The cursor is in a text field of \"\(name)\".")
    }
    public var labelSite: String { pick("Webseite", "Web Site") }
    public var siteHint: String { pick("Nur auf dieser Webseite zeigen (freiwillig).", "Show only on this web site (optional).") }
    public var siteNotAHost: String { pick("Diese Angabe ist kein Rechnername.", "This is not a host name.") }
    public func pageFullForSite(_ limit: Int) -> String {
        pick("Für diese Webseite ist die Seite voll (\(limit) Kacheln).",
             "The page is full for this web site (\(limit) tiles).")
    }

    // Tastenkürzel im Einstellungsfenster
    public var addKeyCombo: String { pick("Tastenkürzel hinzufügen …", "Add Key Combination…") }
    public var labelKeyCombo: String { pick("Tastenkürzel", "Key Combination") }
    public var record: String { pick("Aufnehmen", "Record") }
    public var recording: String { pick("Tasten drücken …", "Press keys…") }
    public var noKeyCombo: String { pick("Kein Kürzel", "None") }
    public var labelKey: String { pick("Taste", "Key") }
    public var chooseKey: String { pick("Taste wählen", "Choose a key") }
    public var systemKeysHint: String { pick("Kürzel, die macOS selbst abfängt (z. B. ⌘Leertaste), stellst du mit den Schaltern ein.", "Set combinations that macOS itself intercepts (such as ⌘Space) with the switches.") }
    public var keyNotUsable: String { pick("Diese Taste lässt sich nicht verwenden.", "This key cannot be used.") }
    public var keyComboAlreadyThere: String { pick("Dieses Kürzel liegt dort schon.", "This key combination is already there.") }
}
