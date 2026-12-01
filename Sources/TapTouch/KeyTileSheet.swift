import SwiftUI
import TapTouchCore

/// Das Blatt für eine Tastenkürzel-Kachel: anlegen (auf der Hauptseite oder der Seite eines
/// Programms) und, auf der Hauptseite, bearbeiten.
struct KeyTileSheet: View {
    let keyLabels: KeyLabelProvider
    /// Nur auf der Seite eines Programms gibt es das Feld „Webseite“.
    let showsSite: Bool
    /// Das Symbol, das die Kachel ohne eigenes zeigt.
    let fallbackSymbol: String
    /// Die Beschriftung des Knopfs: „Hinzufügen“ oder „Sichern“.
    let confirmTitle: String
    /// Kürzel, Titel, Symbol, Webseite. Liefert die Meldung, wenn nichts gespeichert wurde.
    let onConfirm: (KeyCombo, String?, String?, String?) -> String?
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var symbol: String?
    @State private var combo: KeyCombo?
    @State private var siteText = ""
    @State private var problem: String?

    init(keyLabels: KeyLabelProvider, editing tile: ControlTile? = nil, showsSite: Bool, fallbackSymbol: String,
         onConfirm: @escaping (KeyCombo, String?, String?, String?) -> String?) {
        self.keyLabels = keyLabels
        self.showsSite = showsSite
        self.fallbackSymbol = fallbackSymbol
        self.confirmTitle = tile == nil ? texts.addPrompt : texts.save
        self.onConfirm = onConfirm
        _name = State(initialValue: tile?.title ?? "")
        _symbol = State(initialValue: tile?.symbol)
        if case .keys(let existing) = tile?.action {
            _combo = State(initialValue: existing)
        } else {
            _combo = State(initialValue: nil)
        }
    }

    private var site: SiteField { SiteField(showsSite ? siteText : "") }

    /// Wie die Kachel ohne eigenen Namen heißt.
    private var defaultName: String {
        combo.map { displayTitle(ControlTile(title: nil, symbol: nil, action: .keys($0))) } ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Form {
                TextField(texts.labelName, text: $name, prompt: Text(defaultName))
                LabeledContent(texts.labelSymbol) {
                    SymbolPicker(symbol: $symbol, fallback: fallbackSymbol)
                }
                KeyComboField(combo: $combo, keyLabels: keyLabels)
                if showsSite { SiteFieldRow(text: $siteText) }
            }
            if !site.isValid {
                Text(texts.siteNotAHost).font(.callout).foregroundStyle(.orange)
            }
            if let problem {
                Text(problem).font(.callout).foregroundStyle(.orange)
            }
            HStack {
                Spacer()
                Button(texts.cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(confirmTitle) {
                    guard let combo else { return }
                    problem = onConfirm(combo, name, symbol, site.host)
                    if problem == nil { dismiss() }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(combo == nil || !site.isValid)
            }
        }
        .padding(20)
        .frame(width: 460)
        .onChange(of: combo) { problem = nil }
        .onChange(of: siteText) { problem = nil }
    }
}
