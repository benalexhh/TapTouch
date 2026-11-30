/// Die Sprache von TapTouchs eigenen Texten.
public enum Language: Sendable, CaseIterable {
    case german, english

    /// `preferredLocalizations`: die Sprachen, die macOS für das Programm gewählt hat, die beste zuerst.
    /// Deutsch nur, wenn die erste Deutsch ist (`de`, `de-AT`, `de_CH`); sonst Englisch.
    public init(preferredLocalizations: [String]) {
        let code = preferredLocalizations.first?.lowercased()
            .split(whereSeparator: { $0 == "-" || $0 == "_" }).first
        self = code == "de" ? .german : .english
    }
}
