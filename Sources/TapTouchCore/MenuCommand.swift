/// Ein Eintrag der Menüleiste eines Programms, wie macOS ihn liefert.
public struct MenuNode: Equatable, Sendable {
    /// Leer bei einer Trennlinie.
    public let title: String
    /// `false`: ausgegraut.
    public let isEnabled: Bool
    public let shortcut: KeyCombo?
    /// Die Einträge des Menüs oder Untermenüs.
    public let children: [MenuNode]

    public init(title: String, isEnabled: Bool = true, shortcut: KeyCombo? = nil, children: [MenuNode] = []) {
        self.title = title
        self.isEnabled = isEnabled
        self.shortcut = shortcut
        self.children = children
    }
}

/// Einen Menübefehl wiederfinden und entscheiden, was die Kachel tut.
public enum MenuCommand {
    public enum Lookup: Equatable, Sendable {
        /// Die Stellen, die von der Menüleiste zum Eintrag führen.
        case found([Int])
        /// Es gibt den Befehl, aber er ist ausgegraut.
        case disabled
        case missing
    }

    /// `menus`: die Menüs der Menüleiste. Namen werden genau verglichen; nur auf der letzten
    /// Ebene zählen auch die weiteren Namen. Passen dort mehrere Einträge, gilt der erste
    /// verfügbare.
    public static func find(_ path: MenuPath, in menus: [MenuNode]) -> Lookup {
        guard (2...3).contains(path.names.count), let last = path.names.last else { return .missing }
        var level = menus
        var indexPath: [Int] = []
        for name in path.names.dropLast() {
            guard !name.isEmpty, let index = level.firstIndex(where: { $0.title == name }) else { return .missing }
            indexPath.append(index)
            level = level[index].children
        }
        let names = Set([last] + path.alternates).subtracting([""])
        let matches = level.indices.filter { names.contains(level[$0].title) }
        guard !matches.isEmpty else { return .missing }
        guard let index = matches.first(where: { level[$0].isEnabled }) else { return .disabled }
        return .found(indexPath + [index])
    }

    public enum Outcome: Equatable, Sendable {
        /// Den Eintrag an diesen Stellen auslösen.
        case press([Int])
        /// Der Befehl ist nicht zu finden: sein Tastenkürzel schicken.
        case sendKeys(KeyCombo)
        /// Ausgegraut: nichts tun, auch kein Ersatz.
        case unavailable
        case notFound
        /// Der Befehl ist nicht zu finden, und sein Programm ist nicht mehr vorn: Das Ersatz-Kürzel
        /// ginge an ein anderes Programm.
        case notInFront
    }

    /// `canRetry`: Es darf noch einmal gesucht werden, weil das Programm gerade erst nach vorn
    /// kam und seine Menüs vielleicht noch nicht hat. Dann `nil` statt aufzugeben.
    /// `appIsInFront`: Das Programm der Kachel ist jetzt das vorderste. Nur dann darf das
    /// Ersatz-Kürzel gehen; ein Befehl im Menü trifft dagegen immer sein Programm.
    public static func decide(_ lookup: Lookup, fallback: KeyCombo?, canRetry: Bool,
                              appIsInFront: Bool = true) -> Outcome? {
        switch lookup {
        case .found(let indexPath): return .press(indexPath)
        case .disabled: return .unavailable
        case .missing:
            if canRetry { return nil }
            guard let fallback else { return .notFound }
            return appIsInFront ? .sendKeys(fallback) : .notInFront
        }
    }

    private static let namedKeys: [Int: String] = {
        var keys = [36: "return", 48: "tab", 49: "space", 51: "delete", 53: "esc",
                    123: "left", 124: "right", 125: "down", 126: "up"]
        for (index, code) in [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111].enumerated() {
            keys[code] = "f\(index + 1)"
        }
        return keys
    }()

    /// Das Tastenkürzel eines Menüeintrags aus den Angaben von macOS: Zeichen, Zusatztasten als
    /// Zahl (0 nur ⌘, +1 ⇧, +2 ⌥, +4 ⌃, 8 ohne ⌘, 16 Globus-Taste) und bei Sondertasten die
    /// Tastennummer. `nil`, wenn es keines gibt oder es sich in der Datei nicht schreiben lässt.
    public static func shortcut(character: String?, modifiers: Int?, virtualKey: Int?) -> KeyCombo? {
        guard let modifiers, modifiers >= 0, modifiers & 16 == 0, modifiers < 16 else { return nil }
        let key: String
        if let virtualKey, virtualKey >= 0 {
            guard let named = namedKeys[virtualKey] else { return nil }
            key = named
        } else {
            guard let character, !character.isEmpty else { return nil }
            // macOS meldet das Zeichen groß; aus „ß“ wird dabei „SS“.
            let lowered = character == "SS" ? "ß" : character.lowercased()
            guard lowered.count == 1, lowered != "+", !lowered.contains(where: \.isWhitespace) else { return nil }
            key = lowered
        }
        var set: Set<KeyModifier> = []
        if modifiers & 8 == 0 { set.insert(.command) }
        if modifiers & 1 != 0 { set.insert(.shift) }
        if modifiers & 2 != 0 { set.insert(.option) }
        if modifiers & 4 != 0 { set.insert(.control) }
        let combo = KeyCombo(modifiers: set, key: key)
        // Nur, was die Datei auch wieder lesen kann.
        return KeyCombo(parsing: combo.fileText) == combo ? combo : nil
    }

    /// Derselbe Befehl: gleiche Namen bis zur vorletzten Ebene, und der letzte Name des einen
    /// steht unter den Namen des anderen.
    public static func isSame(_ a: MenuPath, _ b: MenuPath) -> Bool {
        guard a.names.count == b.names.count, let lastA = a.names.last, let lastB = b.names.last,
              Array(a.names.dropLast()) == Array(b.names.dropLast()) else { return false }
        return !Set([lastA] + a.alternates).isDisjoint(with: [lastB] + b.alternates)
    }
}
