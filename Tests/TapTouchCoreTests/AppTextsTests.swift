import Testing
@testable import TapTouchCore

/// Jeder Text der App: deutsch wortgleich wie vor der Übersetzung, englisch wie vereinbart.
@Suite struct AppTextsTests {
    @Test func everyAppTextInBothLanguages() {
        let g = Texts(language: .german)
        let e = Texts(language: .english)
        let rows: [(String, String, String, String)] = [
            (g.menuShowSurface, e.menuShowSurface, "Oberfläche zeigen", "Show Surface"),
            (g.menuTouchOn, e.menuTouchOn, "Touch einschalten", "Enable Touch"),
            (g.menuPointerReturns, e.menuPointerReturns, "Zeiger springt zurück", "Return Pointer"),
            (g.menuChooseDisplay, e.menuChooseDisplay, "Bildschirm wählen", "Choose Display"),
            (g.menuNoExternalDisplay, e.menuNoExternalDisplay, "Kein externer Bildschirm", "No External Display"),
            (g.menuSettings, e.menuSettings, "Einstellungen …", "Settings…"),
            (g.menuEditControls, e.menuEditControls, "Steuerung bearbeiten", "Edit Control"),
            (g.menuReloadControls, e.menuReloadControls, "Steuerung neu laden", "Reload Control"),
            (g.menuLastError("X"), e.menuLastError("X"), "Letzter Fehler: X", "Last error: X"),
            (g.menuLaunchAtLogin, e.menuLaunchAtLogin, "Bei Anmeldung starten", "Open at Login"),
            (g.menuQuit, e.menuQuit, "TapTouch beenden", "Quit TapTouch"),
            (g.launchAtLoginFailed, e.launchAtLoginFailed, "„Bei Anmeldung starten“ ließ sich nicht ändern", "\"Open at Login\" could not be changed"),
            (g.settingsWindowTitle, e.settingsWindowTitle, "TapTouch – Einstellungen", "TapTouch Settings"),
            (g.settingsFileUnreadableNow, e.settingsFileUnreadableNow, "Die Einstellungsdatei lässt sich gerade nicht lesen.", "The settings file cannot be read right now."),
            (g.settingsFileChanged, e.settingsFileChanged, "Die Datei wurde inzwischen geändert. Bitte noch einmal versuchen.", "The file has changed in the meantime. Please try again."),
            (g.appHasNoIdentifier("X"), e.appHasNoIdentifier("X"), "„X“ hat keine Kennung und lässt sich nicht hinzufügen.", "\"X\" has no identifier and cannot be added."),
            (g.appAlreadyHasTile("X"), e.appAlreadyHasTile("X"), "„X“ hat schon eine Kachel.", "\"X\" already has a tile."),
            (g.appDoesNotFit("X", limit: 15), e.appDoesNotFit("X", limit: 15), "„X“ passt nicht mehr: Die Steuerung fasst 15 Kacheln.", "\"X\" doesn't fit: Control holds 15 tiles."),
            (g.settingsFileHasProblem, e.settingsFileHasProblem, "Die Einstellungsdatei hat ein Problem. Bis es behoben ist, lässt sich hier nichts ändern.", "The settings file has a problem. Nothing can be changed here until it is fixed."),
            (g.removeTile, e.removeTile, "Kachel entfernen", "Remove tile"),
            (g.addApp, e.addApp, "Programm hinzufügen …", "Add App…"),
            (g.controlsCapacity(15), e.controlsCapacity(15), "Die Steuerung fasst 15 Kacheln.", "Control holds 15 tiles."),
            (g.openFile, e.openFile, "Datei öffnen", "Open File"),
            (g.controlsHint, e.controlsHint, "Kacheln lassen sich durch Ziehen umsortieren. Tastenkürzel, Adressen und Kurzbefehle trägst du in der Datei ein. Tastenkürzel je Programm stehen im Eintrag des Programms unter „kacheln“.", "Drag tiles to reorder them. Key combinations, addresses and shortcuts are entered in the file. Key combinations per app go in the app's entry under \"kacheln\"."),
            (g.kindApp, e.kindApp, "Programm", "App"),
            (g.kindKeys, e.kindKeys, "Tastenkürzel", "Key combination"),
            (g.kindShortcut, e.kindShortcut, "Kurzbefehl", "Shortcut"),
            (g.kindAddress, e.kindAddress, "Adresse", "Address"),
            (g.addPrompt, e.addPrompt, "Hinzufügen", "Add"),
            (g.addMessage, e.addMessage, "Programme für die Steuerung auswählen", "Choose apps for Control"),
            (g.noShortcutsYet, e.noShortcutsYet, "Es gibt noch keine Kurzbefehle.", "There are no shortcuts yet."),
            (g.createShortcutHint, e.createShortcutHint, "Lege in der Kurzbefehle-App einen an; er erscheint dann hier.", "Create one in the Shortcuts app; it will then appear here."),
            (g.shortcutsLoading, e.shortcutsLoading, "Die Kurzbefehle werden abgefragt …", "Loading shortcuts…"),
            (g.openShortcutsApp, e.openShortcutsApp, "Kurzbefehle öffnen", "Open Shortcuts"),
            (g.sectionOnTap, e.sectionOnTap, "Auf dem Tap", "On the Tap"),
            (g.nothingShownYet, e.nothingShownYet, "Noch nichts eingeblendet.", "Nothing shown yet."),
            (g.sectionHidden, e.sectionHidden, "Ausgeblendet", "Hidden"),
            (g.dashCapacity(20), e.dashCapacity(20), "Die Ansicht fasst 20 Kurzbefehle.", "The view holds 20 shortcuts."),
            (g.dashHint, e.dashHint, "Eingeblendete Kurzbefehle lassen sich durch Ziehen umsortieren. Neue Kurzbefehle sind zunächst ausgeblendet.", "Drag shown shortcuts to reorder them. New shortcuts are hidden at first."),
            (g.tileError(title: "X", reason: "Y"), e.tileError(title: "X", reason: "Y"), "„X“: Y", "\"X\": Y"),
            (g.shortcutsCannotStart("X"), e.shortcutsCannotStart("X"), "Kurzbefehle lassen sich nicht starten (X).", "Shortcuts cannot be started (X)."),
            (g.shortcutTimedOut(name: "X", minutes: 2), e.shortcutTimedOut(name: "X", minutes: 2), "Kurzbefehl „X“: nach 2 Minuten nicht fertig.", "Shortcut \"X\": not finished after 2 minutes."),
            (g.shortcutFailed(name: "X", reason: "Y"), e.shortcutFailed(name: "X", reason: "Y"), "Kurzbefehl „X“: Y", "Shortcut \"X\": Y"),
            (g.errorStatus(3), e.errorStatus(3), "Fehler 3", "Error 3"),
            (g.appNotInstalled("X"), e.appNotInstalled("X"), "App „X“ ist nicht installiert.", "App \"X\" is not installed."),
            (g.keyNotInLayout("X"), e.keyNotInLayout("X"), "Taste „X“ gibt es in der aktiven Belegung nicht.", "Key \"X\" does not exist in the active keyboard layout."),
            (g.addressCannotOpen("X"), e.addressCannotOpen("X"), "Adresse „X“ lässt sich nicht öffnen.", "Address \"X\" cannot be opened."),
            (g.moveNotPossible, e.moveNotPossible, "Verschieben nicht möglich: Die Einstellungsdatei hat sich geändert oder hat ein Problem.", "Cannot move: the settings file has changed or has a problem."),
            (g.shortcutsCannotBeListed("X"), e.shortcutsCannotBeListed("X"), "Kurzbefehle lassen sich nicht abfragen: X", "Shortcuts cannot be listed: X"),
            (g.noAnswer(seconds: 5), e.noAnswer(seconds: 5), "keine Antwort nach 5 Sekunden.", "no answer after 5 seconds."),
            (g.commandCrashed, e.commandCrashed, "Der Befehl ist abgestürzt.", "The command crashed."),
            (g.errorStatusSentence(3), e.errorStatusSentence(3), "Fehler 3.", "Error 3."),
            (g.fileCannotBeWritten("X"), e.fileCannotBeWritten("X"), "Die Einstellungsdatei lässt sich nicht schreiben: X", "The settings file cannot be written: X"),
            (g.fileMissing, e.fileMissing, "Einstellungsdatei nicht lesbar: Die Datei fehlt oder lässt sich nicht öffnen.", "Settings file not readable: the file is missing or cannot be opened."),
            (g.fileUnreadable("X"), e.fileUnreadable("X"), "Einstellungsdatei nicht lesbar: X", "Settings file not readable: X"),
            (g.unknownError, e.unknownError, "unbekannter Fehler", "unknown error"),
            (g.noShortcutsShown, e.noShortcutsShown, "Keine Kurzbefehle eingeblendet", "No shortcuts shown"),
            (g.chooseInSettings, e.chooseInSettings, "Im Menü unter „Einstellungen“ auswählen.", "Choose them under \"Settings\" in the menu."),
        ]
        #expect(rows.count == 58)
        for (german, english, expectedGerman, expectedEnglish) in rows {
            #expect(german == expectedGerman)
            #expect(english == expectedEnglish)
        }
    }

    @Test func appPageTexts() {
        let g = Texts(language: .german)
        let e = Texts(language: .english)
        #expect(g.appNotInFront("Chrome") == "„Chrome“ ist nicht nach vorn gekommen.")
        #expect(e.appNotInFront("Chrome") == "\"Chrome\" did not come to the front.")
        #expect(g.kindAppWithShortcuts(3) == "Programm · 3 Kürzel")
        #expect(g.kindAppWithShortcuts(1) == "Programm · 1 Kürzel")
        #expect(e.kindAppWithShortcuts(3) == "App · 3 key combinations")
        #expect(e.kindAppWithShortcuts(1) == "App · 1 key combination")
    }

    @Test func menuCommandTexts() {
        let g = Texts(language: .german)
        let e = Texts(language: .english)
        #expect(g.commandUnavailable("Vorwärts") == "Befehl „Vorwärts“ ist gerade nicht verfügbar.")
        #expect(e.commandUnavailable("Forward") == "Command \"Forward\" is not available right now.")
        #expect(g.commandNotFound("Vorwärts") == "Befehl „Vorwärts“ wurde im Menü nicht gefunden.")
        #expect(e.commandNotFound("Forward") == "Command \"Forward\" was not found in the menu.")
        #expect(g.appNotResponding("Chrome") == "„Chrome“ antwortet nicht.")
        #expect(e.appNotResponding("Chrome") == "\"Chrome\" is not responding.")
        #expect(g.appNotRunning("Chrome") == "„Chrome“ läuft nicht.")
        #expect(e.appNotRunning("Chrome") == "\"Chrome\" is not running.")
    }

    @Test func pageEditorTexts() {
        let g = Texts(language: .german)
        let e = Texts(language: .english)
        let rows: [(String, String, String, String)] = [
            (g.addMenuCommand, e.addMenuCommand, "Menübefehl hinzufügen …", "Add Menu Command…"),
            (g.labelMenu, e.labelMenu, "Menü", "Menu"),
            (g.labelCommand, e.labelCommand, "Befehl", "Command"),
            (g.labelSubmenu, e.labelSubmenu, "Untermenü", "Submenu"),
            (g.labelName, e.labelName, "Name", "Name"),
            (g.labelSymbol, e.labelSymbol, "Symbol", "Symbol"),
            (g.noSymbol, e.noSymbol, "Kein Symbol", "No Symbol"),
            (g.searchSymbols, e.searchSymbols, "Symbol suchen", "Search symbols"),
            (g.symbolName, e.symbolName, "Symbolname", "Symbol name"),
            (g.useSymbolName, e.useSymbolName, "Übernehmen", "Use"),
            (g.chooseMenu, e.chooseMenu, "Menü wählen", "Choose a menu"),
            (g.chooseCommand, e.chooseCommand, "Befehl wählen", "Choose a command"),
            (g.launchApp("Chrome"), e.launchApp("Chrome"), "Chrome starten", "Launch Chrome"),
            (g.menusNeedRunningApp("Chrome"), e.menusNeedRunningApp("Chrome"), "„Chrome“ läuft nicht. Seine Menüs lassen sich nur lesen, wenn es läuft.", "\"Chrome\" is not running. Its menus can only be read while it is running."),
            (g.readingMenus, e.readingMenus, "Die Menüs werden gelesen …", "Reading menus…"),
            (g.commandAlreadyOnPage, e.commandAlreadyOnPage, "Dieser Befehl liegt schon auf der Seite.", "This command is already on the page."),
            (g.pageCapacity(14), e.pageCapacity(14), "Die Seite fasst 14 Kacheln.", "The page holds 14 tiles."),
            (g.editTile, e.editTile, "Bearbeiten", "Edit"),
            (g.otherNames, e.otherNames, "Weitere Namen", "Other Names"),
            (g.otherNamesHint, e.otherNamesHint, "Manche Befehle heißen je nach Zustand anders. Wähle den anderen Namen, während das Programm ihn zeigt.", "Some commands change their name with their state. Choose the other name while the app shows it."),
            (g.chooseOtherName, e.chooseOtherName, "Weiteren Namen wählen", "Choose Another Name"),
            (g.pageEmpty, e.pageEmpty, "Noch keine Kacheln. Füge einen Menübefehl oder ein Tastenkürzel hinzu.", "No tiles yet. Add a menu command or a key combination."),
            (g.save, e.save, "Sichern", "Save"),
            (g.cancel, e.cancel, "Abbrechen", "Cancel"),
            (g.removeOtherName, e.removeOtherName, "Namen entfernen", "Remove name"),
        ]
        for (german, english, expectedGerman, expectedEnglish) in rows {
            #expect(german == expectedGerman)
            #expect(english == expectedEnglish)
        }
    }

    @Test func siteTileTexts() {
        let g = Texts(language: .german)
        let e = Texts(language: .english)
        #expect(g.cursorInTextField("Chrome") == "Der Cursor steht in einem Eingabefeld von „Chrome“.")
        #expect(e.cursorInTextField("Chrome") == "The cursor is in a text field of \"Chrome\".")
    }

    @Test func siteFieldTexts() {
        let g = Texts(language: .german)
        let e = Texts(language: .english)
        #expect(g.labelSite == "Webseite")
        #expect(e.labelSite == "Web Site")
        #expect(g.siteHint == "Nur auf dieser Webseite zeigen (freiwillig).")
        #expect(e.siteHint == "Show only on this web site (optional).")
        #expect(g.siteNotAHost == "Diese Angabe ist kein Rechnername.")
        #expect(e.siteNotAHost == "This is not a host name.")
        #expect(g.pageFullForSite(14) == "Für diese Webseite ist die Seite voll (14 Kacheln).")
        #expect(e.pageFullForSite(14) == "The page is full for this web site (14 tiles).")
    }
}
