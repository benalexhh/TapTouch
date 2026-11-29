/// Welche Kurzbefehle auf Dash zu sehen sind, und in welcher Reihenfolge.
///
/// Gemerkt wird je Eintrag die Kennung (und der zuletzt gesehene Name, nur zur Ansicht).
/// Ein Eintrag gehört allein zu dem Kurzbefehl mit derselben Kennung; am Gerät gemessen
/// übersteht sie das Umbenennen. Über den Namen wird bewusst nicht zugeordnet: Sonst könnte
/// ein nie eingeblendeter Kurzbefehl gleichen Namens auf dem Tap erscheinen.
public struct DashSelection: Equatable, Sendable, Codable {
    public static let maxShown = 20

    /// In der Reihenfolge auf dem Tap. Kann Einträge enthalten, deren Kurzbefehl es gerade nicht gibt.
    private var entries: [ShortcutInfo] = []

    public init() {}

    /// Die eingeblendeten Kurzbefehle, wie sie jetzt heißen.
    public func visible(in available: [ShortcutInfo]) -> [ShortcutInfo] {
        Array(matches(in: available).compactMap { $0 }.prefix(Self.maxShown))
    }

    public func isShown(_ shortcut: ShortcutInfo, in available: [ShortcutInfo]) -> Bool {
        visible(in: available).contains { $0.id == shortcut.id }
    }

    /// `false`, wenn schon `maxShown` eingeblendet sind. Einträge ohne Kurzbefehl werden verworfen.
    @discardableResult
    public mutating func setShown(_ shortcut: ShortcutInfo, _ shown: Bool, in available: [ShortcutInfo]) -> Bool {
        var current = matches(in: available).compactMap { $0 }
        defer { entries = current }
        if shown {
            guard !current.contains(where: { $0.id == shortcut.id }) else { return true }
            guard current.count < Self.maxShown else { return false }
            current.append(shortcut)
        } else {
            current.removeAll { $0.id == shortcut.id }
        }
        return true
    }

    /// Verschiebt innerhalb der sichtbaren Kacheln; `to` ist die Stelle danach.
    /// Einträge ohne Kurzbefehl bleiben gemerkt.
    public mutating func move(from: Int, to: Int, in available: [ShortcutInfo]) {
        let matched = matches(in: available)
        var shown = matched.compactMap { $0 }
        guard shown.indices.contains(from), shown.indices.contains(to) else { return }
        shown.insert(shown.remove(at: from), at: to)
        let missing = zip(entries, matched).filter { $0.1 == nil }.map(\.0)
        entries = shown + missing
    }

    /// Merkt sich die aktuellen Namen und Kennungen der zugeordneten Kurzbefehle.
    public mutating func sync(with available: [ShortcutInfo]) {
        entries = zip(entries, matches(in: available)).map { $1 ?? $0 }
    }

    /// Je Eintrag der Kurzbefehl mit derselben Kennung, falls es ihn gerade gibt.
    private func matches(in available: [ShortcutInfo]) -> [ShortcutInfo?] {
        entries.map { entry in available.first { $0.id == entry.id } }
    }
}
