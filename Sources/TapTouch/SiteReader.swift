import AppKit
import ApplicationServices
import TapTouchCore

/// Liest über die Bedienungshilfen, welche Webseite in einem Browser gerade offen ist und ob der
/// Cursor in einem seiner Textfelder steht. Blockiert bis zur Frist: nie auf dem Main-Thread rufen.
enum SiteReader {
    /// Safaris Adressfeld; Chrome nennt die Adresse schon am Fenster.
    private static let addressFieldIdentifier = "WEB_BROWSER_ADDRESS_AND_SEARCH_FIELD"
    private static let textRoles: Set<String> = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]

    private struct NoAnswer: Error {}

    /// Die ganze Abfrage darf höchstens so lange dauern, nicht nur jede einzelne Anfrage.
    private static let totalTime: TimeInterval = 1

    /// `nil`, wenn es das Attribut nicht gibt. Wirft, wenn das Programm nicht antwortet: Dann
    /// wird nicht weitergefragt.
    private static func attribute(_ element: AXUIElement, _ name: String) throws -> AnyObject? {
        var value: AnyObject?
        switch AXUIElementCopyAttributeValue(element, name as CFString, &value) {
        case .success: return value
        case .cannotComplete, .invalidUIElement: throw NoAnswer()
        default: return nil
        }
    }

    private static func element(_ value: AnyObject?) -> AXUIElement? {
        guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        // swiftlint:disable:next force_cast
        return (value as! AXUIElement)
    }

    private static func application(_ bundleID: String) -> AXUIElement? {
        MenuReader.ensureTimeout()
        guard AXIsProcessTrusted() else { return nil }
        let running = NSWorkspace.shared.runningApplications.first {
            $0.bundleIdentifier?.lowercased() == bundleID.lowercased() && !$0.isTerminated
        }
        return running.map { AXUIElementCreateApplication($0.processIdentifier) }
    }

    /// Der Rechnername des aktiven Tabs im vordersten Fenster (im Video-Vollbild: im Hauptfenster
    /// dahinter), klein und ohne `www.`; `nil`,
    /// wenn sich keine Adresse lesen lässt oder das Programm nicht antwortet.
    static func currentHost(bundleID: String) -> String? {
        (try? readHost(bundleID: bundleID)) ?? nil
    }

    private static func readHost(bundleID: String) throws -> String? {
        guard let app = application(bundleID) else { return nil }
        let deadline = Date().addingTimeInterval(totalTime)
        let focused = try element(attribute(app, kAXFocusedWindowAttribute))
        if let focused, let host = try host(inWindow: focused, bundleID: bundleID, deadline: deadline) {
            return host
        }
        // Im Video-Vollbild zeigt Safari das Video in einem eigenen Fenster ohne Adresse (gemessen
        // am 2026-12-01). Das Browser-Fenster mit dem Tab ist dann weiter das Hauptfenster.
        guard let main = try element(attribute(app, kAXMainWindowAttribute)),
              focused.map({ !CFEqual($0, main) }) ?? true else { return nil }
        return try host(inWindow: main, bundleID: bundleID, deadline: deadline)
    }

    /// Die Webseite, die dieses Fenster zeigt; `nil`, wenn es keine Adresse nennt.
    private static func host(inWindow window: AXUIElement, bundleID: String, deadline: Date) throws -> String? {
        if let document = try attribute(window, kAXDocumentAttribute) as? String {
            return SiteIcon.host(from: document)
        }
        // Nur Safari nennt die Adresse statt am Fenster in seinem Adressfeld, ein paar Ebenen tiefer.
        guard BrowserAddress.usesAddressField(bundleID: bundleID) else { return nil }
        var queue: [(element: AXUIElement, depth: Int)] = [(window, 0)]
        var seen = 0
        while !queue.isEmpty, seen < 150, Date() < deadline {
            let (current, depth) = queue.removeFirst()
            seen += 1
            if try attribute(current, kAXIdentifierAttribute) as? String == addressFieldIdentifier {
                let hasCursor = try attribute(current, kAXFocusedAttribute) as? Bool ?? false
                return BrowserAddress.host(fieldValue: try attribute(current, kAXValueAttribute) as? String,
                                           fieldHasCursor: hasCursor)
            }
            guard depth < 5, let children = try attribute(current, kAXChildrenAttribute) as? [AnyObject] else { continue }
            queue.append(contentsOf: children.compactMap { element($0) }.map { ($0, depth + 1) })
        }
        return nil
    }

    /// Steht der Cursor in einem Textfeld des Programms selbst (etwa der Adressleiste)?
    /// Felder auf der Webseite meldet der Browser nicht.
    static func cursorIsInTextField(bundleID: String) -> Bool {
        guard let app = application(bundleID),
              let focused = element(try? attribute(app, kAXFocusedUIElementAttribute)),
              let role = (try? attribute(focused, kAXRoleAttribute)) as? String else { return false }
        return textRoles.contains(role)
    }
}
