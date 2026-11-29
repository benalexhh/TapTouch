import Foundation

/// Ein Kurzbefehl aus der Kurzbefehle-App.
public struct ShortcutInfo: Equatable, Hashable, Sendable, Codable {
    /// Die Kennung, mit der macOS ihn führt.
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// Wertet die Ausgabe von `shortcuts list --show-identifiers` aus.
public enum ShortcutList {
    public static func parse(_ output: String) -> [ShortcutInfo] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            let text = line.trimmingCharacters(in: .whitespaces)
            // Die Kennung steht in der letzten Klammer; der Name davor darf selbst Klammern enthalten.
            guard text.hasSuffix(")"), let open = text.range(of: " (", options: .backwards) else { return nil }
            let id = String(text[open.upperBound...].dropLast())
            let name = text[..<open.lowerBound].trimmingCharacters(in: .whitespaces)
            guard looksLikeIdentifier(id), !name.isEmpty else { return nil }
            return ShortcutInfo(id: id, name: name)
        }
    }

    /// Fünf Gruppen aus Hex-Ziffern: 8-4-4-4-12.
    private static func looksLikeIdentifier(_ text: String) -> Bool {
        let groups = text.split(separator: "-", omittingEmptySubsequences: false)
        return groups.map(\.count) == [8, 4, 4, 4, 12] && groups.allSatisfy { $0.allSatisfy(\.isHexDigit) }
    }
}
