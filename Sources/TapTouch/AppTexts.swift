import AppKit
import TapTouchCore

/// Die Texte in der Sprache, die macOS für TapTouch gewählt hat. Einmal beim Start gelesen.
let texts = Texts(language: Language(preferredLocalizations: Bundle.main.preferredLocalizations))

/// Der Name eines Programms, wie macOS ihn in der gewählten Sprache zeigt; `nil`, wenn es nicht installiert ist.
func appDisplayName(bundleID: String) -> String? {
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
    return appDisplayName(at: url)
}

func appDisplayName(at url: URL) -> String {
    let name = FileManager.default.displayName(atPath: url.path)
    return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
}

/// Der Name einer Kachel der Steuerung: ihr Titel aus der Datei, sonst aus ihrer Aktion.
func displayTitle(_ tile: ControlTile) -> String {
    TileNaming.title(for: tile, texts: texts, appName: appDisplayName(bundleID:))
}
