import Foundation

/// Das Symbol einer Webseite, das eine Kürzel-Kachel als Abzeichen zeigt: woher es kommt und
/// wie es abgelegt heißt. Das Holen selbst macht die App.
public enum SiteIcon {
    /// Der Rechnername aus einem Namen (`youtube.com`) oder einer `http`/`https`-Adresse: klein
    /// geschrieben, ohne vorangestelltes `www.`. `nil`, wenn keiner lesbar ist.
    public static func host(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else { return nil }
        var host: String
        if trimmed.contains("://") {
            guard let parts = URLComponents(string: trimmed), let scheme = parts.scheme?.lowercased(),
                  scheme == "http" || scheme == "https", let named = parts.host else { return nil }
            host = named
        } else {
            host = String(trimmed.prefix { $0 != "/" && $0 != ":" && $0 != "?" && $0 != "#" })
        }
        host = host.lowercased()
        if host.hasPrefix("www.") { host.removeFirst(4) }
        return isHostName(host) ? host : nil
    }

    /// Mindestens zwei Teile aus Buchstaben, Ziffern und Bindestrichen, mit Punkten getrennt.
    private static func isHostName(_ host: String) -> Bool {
        guard host.count <= 253 else { return false }
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        // Ein Name, keine Zahlenadresse: Der letzte Teil besteht nicht nur aus Ziffern.
        guard labels.count >= 2, let last = labels.last, !last.allSatisfy(\.isNumber) else { return false }
        return labels.allSatisfy { label in
            !label.isEmpty && label.count <= 63 && !label.hasPrefix("-") && !label.hasSuffix("-")
                && label.allSatisfy { allowed.contains($0) && $0 != "." }
        }
    }

    private static let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789.-")

    /// Der Dateiname der Ablage. Enthält nur Kleinbuchstaben, Ziffern, Punkt und Bindestrich und
    /// beginnt nie mit einem Punkt, damit er den Ordner nicht verlassen kann.
    public static func fileName(for host: String) -> String {
        let kept = host.lowercased().filter { allowed.contains($0) }
        let stem = String(kept.drop { $0 == "." }.prefix(100))
        return (stem.isEmpty ? "seite" : stem) + ".png"
    }

    /// Nur `https` und nur Rechner mit einem öffentlichen Namen: nicht `localhost`, kein Name
    /// ohne Punkt, keine Zahlenadresse. So lässt sich TapTouch von einer Seite nicht auf Geräte
    /// im eigenen Netz schicken.
    public static func isFetchable(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased() else { return false }
        return isHostName(host)
    }

    /// Längere `<link>`-Marken werden übergangen; echte sind viel kürzer.
    private static let maxTagLength = 4096

    public static func homepage(of host: String) -> URL? {
        URL(string: "https://\(host)/")
    }

    /// Das klassische Symbol, wenn die Startseite keines nennt.
    public static func fallback(for host: String) -> URL? {
        URL(string: "https://\(host)/favicon.ico")
    }

    /// Die Symbole, die eine Startseite in `<link rel="icon" …>` nennt, das größte zuerst.
    /// Nur `https`-Adressen; alles andere (`http`, `data:`, `javascript:`) wird übergangen.
    public static func candidates(inHTML html: String, base: URL) -> [URL] {
        // Der Kopf einer Seite steht vorn; mehr muss nicht durchsucht werden.
        let text = String(html.prefix(512 * 1024))
        var found: [(url: URL, size: Int)] = []
        var position = text.startIndex
        while let start = text.range(of: "<link", options: .caseInsensitive, range: position..<text.endIndex) {
            guard let end = text.range(of: ">", range: start.upperBound..<text.endIndex) else { break }
            position = end.upperBound
            guard text.distance(from: start.upperBound, to: end.lowerBound) <= maxTagLength else { continue }
            let attributes = attributes(in: String(text[start.upperBound..<end.lowerBound]))
            let rel = (attributes["rel"] ?? "").lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
            let isTouchIcon = rel.contains { $0.hasPrefix("apple-touch-icon") }
            guard isTouchIcon || rel.contains("icon"), let href = attributes["href"], !href.isEmpty,
                  let url = URL(string: href, relativeTo: base)?.absoluteURL,
                  isFetchable(url) else { continue }
            found.append((url, size(attributes["sizes"], isTouchIcon: isTouchIcon)))
        }
        // Stabil sortieren: Bei gleicher Größe gilt die Reihenfolge der Seite.
        return found.enumerated().sorted { ($0.element.size, -$0.offset) > ($1.element.size, -$1.offset) }
            .map(\.element.url)
    }

    private static func size(_ sizes: String?, isTouchIcon: Bool) -> Int {
        let tokens = (sizes ?? "").lowercased().split(whereSeparator: \.isWhitespace)
        if tokens.contains("any") { return 512 }
        let widths = tokens.compactMap { Int($0.prefix { $0 != "x" }) }
        return widths.max() ?? (isTouchIcon ? 180 : 16)
    }

    private static let attributePattern = try? NSRegularExpression(
        pattern: #"([a-zA-Z-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))"#)

    /// Die Attribute einer Marke, Namen klein geschrieben.
    private static func attributes(in tag: String) -> [String: String] {
        guard let pattern = attributePattern else { return [:] }
        var result: [String: String] = [:]
        let whole = NSRange(tag.startIndex..., in: tag)
        for match in pattern.matches(in: tag, range: whole) {
            guard let nameRange = Range(match.range(at: 1), in: tag) else { continue }
            let value = (2...4).compactMap { Range(match.range(at: $0), in: tag) }.first.map { String(tag[$0]) } ?? ""
            result[tag[nameRange].lowercased()] = value
        }
        return result
    }
}
