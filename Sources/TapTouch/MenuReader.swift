import AppKit
import ApplicationServices
import TapTouchCore

/// Liest die Menüleiste eines laufenden Programms über die Bedienungshilfen und löst Befehle aus.
///
/// Jede Anfrage an das Programm hat eine Frist; antwortet es nicht, bricht das Lesen beim ersten
/// Ausbleiben ab. Die Aufrufe blockieren bis dahin: nie auf dem Main-Thread rufen.
enum MenuReader {
    enum Failure: Error, Equatable {
        case notRunning
        /// Die Freigabe „Bedienungshilfen“ fehlt.
        case notTrusted
        /// Das Programm antwortet nicht, oder der Eintrag ist nicht mehr dort, wo er war.
        case noAnswer
    }

    /// Frist je Anfrage, in Sekunden.
    private static let timeout: Float = 1
    /// Menüleiste → Menü → Untermenü.
    private static let maxDepth = 2

    private static let setTimeoutOnce: Void = {
        // Am systemweiten Element gesetzt gilt die Frist für alle Anfragen dieses Programms.
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), timeout)
    }()

    /// Setzt die Frist für alle Anfragen dieses Programms an andere; mehrfach rufen schadet nicht.
    static func ensureTimeout() {
        _ = setTimeoutOnce
    }

    /// `nil`, wenn es das Attribut nicht gibt. Wirft, wenn das Programm nicht antwortet.
    private static func attribute(_ element: AXUIElement, _ name: String) throws -> AnyObject? {
        var value: AnyObject?
        switch AXUIElementCopyAttributeValue(element, name as CFString, &value) {
        case .success: return value
        case .cannotComplete, .invalidUIElement, .notImplemented: throw Failure.noAnswer
        default: return nil
        }
    }

    private static func children(_ element: AXUIElement) throws -> [AXUIElement] {
        (try attribute(element, kAXChildrenAttribute) as? [AXUIElement]) ?? []
    }

    /// Die Einträge des Menüs, das an einem Eintrag der Menüleiste oder an einem Menüpunkt hängt.
    private static func items(of element: AXUIElement) throws -> [AXUIElement] {
        guard let menu = try children(element).first else { return [] }
        return try children(menu)
    }

    /// Die Menüs des Programms ohne das Apple-Menü.
    private static func topMenus(bundleID: String) throws -> [AXUIElement] {
        _ = setTimeoutOnce
        guard AXIsProcessTrusted() else { throw Failure.notTrusted }
        let running = NSWorkspace.shared.runningApplications.first {
            $0.bundleIdentifier?.lowercased() == bundleID.lowercased() && !$0.isTerminated
        }
        guard let running else { throw Failure.notRunning }
        let app = AXUIElementCreateApplication(running.processIdentifier)
        guard let bar = try attribute(app, kAXMenuBarAttribute) else { throw Failure.noAnswer }
        // swiftlint:disable:next force_cast
        return Array(try children(bar as! AXUIElement).dropFirst())
    }

    private static func node(_ element: AXUIElement, depth: Int) throws -> MenuNode {
        let title = try attribute(element, kAXTitleAttribute) as? String ?? ""
        // Trennlinien bleiben als leere Einträge stehen, damit die Stellen stimmen.
        guard !title.isEmpty else { return MenuNode(title: "", isEnabled: false) }
        let isEnabled = try attribute(element, kAXEnabledAttribute) as? Bool ?? false
        let shortcut = MenuCommand.shortcut(
            character: try attribute(element, kAXMenuItemCmdCharAttribute) as? String,
            modifiers: try attribute(element, kAXMenuItemCmdModifiersAttribute) as? Int,
            virtualKey: try attribute(element, kAXMenuItemCmdVirtualKeyAttribute) as? Int)
        let below = depth < maxDepth ? try items(of: element).map { try node($0, depth: depth + 1) } : []
        return MenuNode(title: title, isEnabled: isEnabled, shortcut: shortcut, children: below)
    }

    /// Die Menüleiste ohne Apple-Menü, bis zu den Einträgen der Untermenüs.
    static func read(bundleID: String) -> Result<[MenuNode], Failure> {
        do {
            return .success(try topMenus(bundleID: bundleID).map { try node($0, depth: 0) })
        } catch {
            return .failure(error as? Failure ?? .noAnswer)
        }
    }

    /// Löst den Eintrag an diesen Stellen aus. Heißt er nicht mehr `expectedTitle` (das Menü hat
    /// sich seit dem Lesen geändert), geschieht nichts.
    static func press(_ indexPath: [Int], expectedTitle: String, bundleID: String) -> Result<Void, Failure> {
        do {
            var level = try topMenus(bundleID: bundleID)
            var target: AXUIElement?
            for (depth, index) in indexPath.enumerated() {
                guard level.indices.contains(index) else { return .failure(.noAnswer) }
                target = level[index]
                if depth < indexPath.count - 1 { level = try items(of: level[index]) }
            }
            guard let target, try attribute(target, kAXTitleAttribute) as? String == expectedTitle else {
                return .failure(.noAnswer)
            }
            switch AXUIElementPerformAction(target, kAXPressAction as CFString) {
            case .success, .cannotComplete:
                // Der Eintrag hat eben noch geantwortet. Läuft jetzt die Frist ab, hält der Befehl
                // selbst das Programm auf, etwa mit einem Dialog („Drucken …“): Er ist ausgelöst.
                return .success(())
            default:
                return .failure(.noAnswer)
            }
        } catch {
            return .failure(error as? Failure ?? .noAnswer)
        }
    }
}
