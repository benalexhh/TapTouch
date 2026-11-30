import Foundation

/// Wie eine Kachel der Steuerung heißt.
public enum TileNaming {
    /// Ein eingetragener Titel gilt wörtlich. Sonst ergibt sich der Name aus der Aktion.
    /// `appName` liefert den Namen eines Programms zu seiner Kennung, wie das System ihn zeigt.
    public static func title(for tile: ControlTile, texts: Texts, appName: (String) -> String?) -> String {
        if let title = tile.title { return title }
        switch tile.action {
        case .app(let bundleID):
            guard let name = appName(bundleID), !name.isEmpty else { return bundleID }
            return name
        case .keys(let combo):
            return texts.name(for: combo) ?? texts.notation(for: combo)
        case .shortcut(let name):
            return name
        case .address(let address):
            return webHost(of: address) ?? address
        case .menu(let path):
            return path.names.last ?? ""
        }
    }

    /// Der Rechnername einer Web-Adresse ohne vorangestelltes `www.`; `nil` bei allem anderen.
    static func webHost(of address: String) -> String? {
        guard let parts = URLComponents(string: address), let scheme = parts.scheme?.lowercased(),
              scheme == "http" || scheme == "https", var host = parts.host?.lowercased() else { return nil }
        if host.hasPrefix("www.") { host.removeFirst(4) }
        return host.isEmpty ? nil : host
    }
}
