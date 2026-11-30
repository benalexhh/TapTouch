/// Eine Auswahl aus Apples Symbolsatz für die Kacheln von Menübefehlen, nach Themen geordnet.
/// Jeder andere Symbolname lässt sich im Einstellungsfenster zusätzlich eintippen.
public enum SymbolCatalog {
    /// Das Symbol einer Menü-Kachel, für die keines gewählt ist.
    public static let menuDefault = "filemenu.and.selection"

    /// Symbole, deren Name alle Wörter der Suche enthält, in der Reihenfolge des Katalogs.
    /// Die Namen sind englisch. Eine leere Suche zeigt alle.
    public static func search(_ query: String) -> [String] {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return all }
        return all.filter { name in words.allSatisfy { name.contains($0) } }
    }

    public static let all: [String] = [
        // Fenster und Tabs
        "macwindow", "macwindow.badge.plus", "macwindow.on.rectangle", "rectangle", "rectangle.on.rectangle",
        "rectangle.split.2x1", "rectangle.split.1x2", "rectangle.split.3x1", "rectangle.stack",
        "rectangle.stack.badge.plus", "rectangle.portrait", "rectangle.grid.2x2", "rectangle.grid.1x2",
        "rectangle.3.group", "square", "square.on.square", "square.split.2x1", "square.grid.2x2", "square.grid.3x3",
        "square.stack", "plus.square", "plus.square.on.square", "minus.square", "xmark.square", "plus.rectangle",
        "plus.rectangle.on.rectangle", "sidebar.left", "sidebar.right", "sidebar.leading", "sidebar.trailing",
        "menubar.rectangle", "menubar.dock.rectangle", "dock.rectangle", "filemenu.and.selection",
        "contextualmenu.and.cursorarrow", "uiwindow.split.2x1", "inset.filled.rectangle", "pip", "pip.enter",
        "pip.exit", "arrow.up.left.and.arrow.down.right", "arrow.down.right.and.arrow.up.left",
        "arrow.up.backward.and.arrow.down.forward", "arrow.down.forward.and.arrow.up.backward",
        "arrow.up.left.and.down.right.magnifyingglass", "rectangle.expand.vertical", "rectangle.compress.vertical",
        "pin", "pin.fill", "pin.slash",
        // Dateien
        "doc", "doc.fill", "doc.text", "doc.richtext", "doc.on.doc", "doc.badge.plus", "doc.on.clipboard",
        "doc.text.magnifyingglass", "folder", "folder.fill", "folder.badge.plus", "tray", "tray.full",
        "tray.and.arrow.down", "tray.and.arrow.up", "archivebox", "externaldrive", "internaldrive", "printer",
        "scanner", "square.and.arrow.up", "square.and.arrow.down", "square.and.arrow.up.on.square",
        "square.and.pencil", "arrow.down.doc", "arrow.up.doc", "arrow.down.circle", "arrow.up.circle",
        "arrow.down.to.line", "arrow.up.to.line", "icloud", "icloud.and.arrow.down", "icloud.and.arrow.up",
        "paperclip", "link", "link.badge.plus",
        // Bearbeiten
        "pencil", "pencil.circle", "pencil.and.outline", "pencil.tip", "highlighter", "eraser", "scissors", "trash",
        "trash.fill", "trash.slash", "arrow.uturn.backward", "arrow.uturn.forward", "arrow.uturn.left",
        "arrow.uturn.right", "arrow.clockwise", "arrow.counterclockwise", "arrow.triangle.2.circlepath",
        "arrow.2.squarepath", "clipboard", "list.clipboard", "checkmark", "checkmark.circle", "checkmark.square",
        "xmark", "xmark.circle", "plus", "plus.circle", "minus", "minus.circle", "textformat", "textformat.size",
        "bold", "italic", "underline", "strikethrough", "text.alignleft", "text.aligncenter", "text.alignright",
        "list.bullet", "list.number", "list.dash", "character.cursor.ibeam", "text.cursor", "selection.pin.in.out",
        "wand.and.stars", "paintbrush", "paintpalette", "eyedropper", "crop", "rotate.left", "rotate.right",
        "lasso",
        // Ansicht
        "eye", "eye.slash", "eye.fill", "magnifyingglass", "plus.magnifyingglass", "minus.magnifyingglass",
        "1.magnifyingglass", "text.magnifyingglass", "sparkle.magnifyingglass", "line.3.horizontal",
        "line.3.horizontal.decrease", "slider.horizontal.3", "slider.vertical.3", "square.grid.2x2.fill",
        "list.bullet.rectangle", "rectangle.grid.3x2", "tablecells", "sun.max", "sun.min", "moon", "moon.fill",
        "circle.lefthalf.filled", "textformat.size.larger", "textformat.size.smaller", "ruler", "grid",
        // Navigation und Pfeile
        "arrow.left", "arrow.right", "arrow.up", "arrow.down", "arrow.left.circle", "arrow.right.circle",
        "arrow.up.circle.fill", "arrow.down.circle.fill", "arrow.left.square", "arrow.right.square",
        "arrow.up.left", "arrow.up.right", "arrow.down.left", "arrow.down.right", "arrow.left.arrow.right",
        "arrow.up.arrow.down", "arrow.left.to.line", "arrow.right.to.line", "arrow.turn.up.left",
        "arrow.turn.up.right", "arrow.turn.down.left", "arrow.turn.down.right", "arrow.up.forward",
        "arrow.up.forward.square", "arrow.up.right.square", "chevron.left", "chevron.right", "chevron.up",
        "chevron.down", "chevron.backward", "chevron.forward", "chevron.left.2", "chevron.right.2",
        "chevron.up.chevron.down", "chevron.left.forwardslash.chevron.right", "house", "house.fill", "location",
        "location.fill", "map", "mappin", "safari", "globe", "network", "bookmark", "bookmark.fill", "book",
        "book.closed", "books.vertical", "clock", "clock.arrow.circlepath", "calendar", "star", "star.fill",
        "heart", "heart.fill", "flag", "flag.fill", "tag",
        // Medien
        "play", "play.fill", "pause", "pause.fill", "stop", "stop.fill", "playpause", "playpause.fill", "backward",
        "backward.fill", "forward", "forward.fill", "backward.end", "forward.end", "backward.frame",
        "forward.frame", "gobackward", "goforward", "gobackward.5", "goforward.5", "gobackward.10", "goforward.10",
        "gobackward.15", "goforward.15", "gobackward.30", "goforward.30", "repeat", "repeat.1", "shuffle",
        "speaker", "speaker.fill", "speaker.slash", "speaker.slash.fill", "speaker.wave.1", "speaker.wave.2",
        "speaker.wave.3", "speaker.plus", "speaker.minus", "mic", "mic.fill", "mic.slash", "music.note",
        "music.note.list", "headphones", "video", "video.fill", "video.slash", "camera", "camera.fill",
        "camera.viewfinder", "photo", "photo.on.rectangle", "film", "tv", "play.rectangle", "play.rectangle.fill",
        "play.tv", "captions.bubble", "airplayvideo", "airplayaudio", "record.circle", "waveform",
        // Kommunikation
        "envelope", "envelope.fill", "envelope.open", "envelope.badge", "paperplane", "paperplane.fill", "message",
        "message.fill", "bubble.left", "bubble.right", "bubble.left.and.bubble.right", "phone", "phone.fill",
        "video.badge.plus", "person", "person.fill", "person.2", "person.crop.circle", "person.badge.plus", "at",
        "bell", "bell.fill", "bell.slash", "arrowshape.turn.up.left", "arrowshape.turn.up.left.2",
        "arrowshape.turn.up.right", "arrowshape.turn.up.forward", "tray.2", "flag.slash",
        // Werkzeuge
        "gear", "gearshape", "gearshape.fill", "gearshape.2", "wrench", "hammer", "wrench.and.screwdriver",
        "screwdriver", "terminal", "apple.terminal", "keyboard", "command", "option", "control", "shift",
        "capslock", "escape", "delete.left", "delete.right", "return", "cursorarrow", "cursorarrow.click",
        "hand.tap", "hand.point.up.left", "lock", "lock.fill", "lock.open", "key", "shield", "checkmark.shield",
        "bolt", "bolt.fill", "bolt.slash", "power", "restart", "sleep", "timer", "stopwatch", "alarm", "hourglass",
        "battery.100", "wifi", "wifi.slash", "antenna.radiowaves.left.and.right", "dot.radiowaves.left.and.right",
        "cpu", "memorychip", "display", "desktopcomputer", "laptopcomputer", "printer.fill", "qrcode",
        "barcode.viewfinder", "function", "sum", "percent", "number",
        // Allgemeines
        "info", "info.circle", "questionmark", "questionmark.circle", "exclamationmark.triangle",
        "exclamationmark.circle", "ellipsis", "ellipsis.circle", "circle", "circle.fill", "square.fill", "triangle",
        "diamond", "app", "app.badge", "app.dashed", "apps.iphone", "square.grid.3x3.fill", "sparkles", "lightbulb",
        "lightbulb.fill", "flame", "drop", "leaf", "cloud", "cloud.sun", "cart", "bag", "creditcard", "gift",
        "banknote", "chart.bar", "chart.pie", "chart.line.uptrend.xyaxis", "list.star", "text.badge.plus",
        "text.badge.checkmark", "hand.thumbsup", "hand.thumbsdown", "hand.raised", "face.smiling", "translate",
        "character.bubble", "textformat.abc", "abc", "globe.europe.africa", "building.2", "graduationcap",
        "briefcase", "puzzlepiece", "puzzlepiece.extension", "gamecontroller", "die.face.5", "dice",
    ]
}
