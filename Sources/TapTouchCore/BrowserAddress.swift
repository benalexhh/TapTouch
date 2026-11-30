/// Regeln dafür, woher die Adresse der offenen Webseite kommt, wenn ein Browser sie nicht am
/// Fenster nennt.
public enum BrowserAddress {
    private static let addressFieldBrowsers: Set<String> = ["com.apple.safari", "com.apple.safaritechnologypreview"]

    /// Safari nennt die Adresse nur in seinem Adressfeld. Bei allen anderen Programmen wird
    /// dort nicht gesucht.
    public static func usesAddressField(bundleID: String) -> Bool {
        addressFieldBrowsers.contains(bundleID.lowercased())
    }

    /// Der Rechnername aus dem Wert des Adressfelds. Steht der Cursor im Feld, zeigt es, was
    /// gerade getippt wird, und nicht die offene Seite: dann `nil`.
    public static func host(fieldValue: String?, fieldHasCursor: Bool) -> String? {
        guard !fieldHasCursor, let fieldValue else { return nil }
        return SiteIcon.host(from: fieldValue)
    }
}
