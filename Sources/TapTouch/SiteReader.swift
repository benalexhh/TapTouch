import AppKit
import ApplicationServices
import TapTouchCore

/// Liest über die Bedienungshilfen, welche Webseite in einem Browser gerade offen ist und ob der
/// Cursor in einem seiner Textfelder steht. Blockiert bis zur Frist: nie auf dem Main-Thread rufen.
enum SiteReader {
    /// Safaris Adressfeld; Chrome nennt die Adresse schon am Fenster.
    private static let addressFieldIdentifier = "WEB_BROWSER_ADDRESS_AND_SEARCH_FIELD"
    private static let textRoles: Set<String> = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]

    private static func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        var value: AnyObject?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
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

    /// Der Rechnername des aktiven Tabs im vordersten Fenster, klein und ohne `www.`; `nil`,
    /// wenn sich keine Adresse lesen lässt.
    static func currentHost(bundleID: String) -> String? {
        guard let app = application(bundleID),
              let window = element(attribute(app, kAXFocusedWindowAttribute))
                ?? element(attribute(app, kAXMainWindowAttribute)) else { return nil }
        if let document = attribute(window, kAXDocumentAttribute) as? String, let host = SiteIcon.host(from: document) {
            return host
        }
        // Safari: der Wert des Adressfelds, ein paar Ebenen unter dem Fenster.
        var queue: [(element: AXUIElement, depth: Int)] = [(window, 0)]
        var seen = 0
        while !queue.isEmpty, seen < 150 {
            let (current, depth) = queue.removeFirst()
            seen += 1
            if attribute(current, kAXIdentifierAttribute) as? String == addressFieldIdentifier {
                return (attribute(current, kAXValueAttribute) as? String).flatMap(SiteIcon.host(from:))
            }
            guard depth < 5, let children = attribute(current, kAXChildrenAttribute) as? [AnyObject] else { continue }
            queue.append(contentsOf: children.compactMap { element($0) }.map { ($0, depth + 1) })
        }
        return nil
    }

    /// Steht der Cursor in einem Textfeld des Programms selbst (etwa der Adressleiste)?
    /// Felder auf der Webseite meldet der Browser nicht.
    static func cursorIsInTextField(bundleID: String) -> Bool {
        guard let app = application(bundleID),
              let focused = element(attribute(app, kAXFocusedUIElementAttribute)),
              let role = attribute(focused, kAXRoleAttribute) as? String else { return false }
        return textRoles.contains(role)
    }
}
