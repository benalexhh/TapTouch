import AppKit
import SwiftUI
import TapTouchCore

/// Ein Knopf, der das gewählte Symbol zeigt und ein Raster mit Suche aufklappt.
struct SymbolPicker: View {
    @Binding var symbol: String?
    /// Was die Kachel ohne eigenes Symbol zeigt.
    let fallback: String
    @State private var isOpen = false
    @State private var query = ""
    @State private var typedName = ""

    var body: some View {
        Button {
            isOpen = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol ?? fallback)
                    .frame(width: 22, height: 18)
                    .foregroundStyle(symbol == nil ? .secondary : .primary)
                Image(systemName: "chevron.down").font(.caption2)
            }
        }
        .popover(isPresented: $isOpen, arrowEdge: .bottom) { grid }
    }

    private var typed: String { typedName.trimmingCharacters(in: .whitespaces) }

    /// Nur Namen, zu denen macOS ein Symbol hat.
    private var typedIsValid: Bool {
        !typed.isEmpty && NSImage(systemSymbolName: typed, accessibilityDescription: nil) != nil
    }

    private var grid: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField(texts.searchSymbols, text: $query)
                .textFieldStyle(.roundedBorder)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 4), count: 9), spacing: 4) {
                    ForEach(SymbolCatalog.search(query), id: \.self) { name in
                        Button {
                            symbol = name
                            isOpen = false
                        } label: {
                            Image(systemName: name)
                                .font(.system(size: 15))
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .background(RoundedRectangle(cornerRadius: 5)
                            .fill(name == symbol ? Color.accentColor.opacity(0.3) : Color.clear))
                        .help(name)
                    }
                }
                .padding(2)
            }
            .frame(height: 220)
            HStack {
                TextField(texts.symbolName, text: $typedName)
                    .textFieldStyle(.roundedBorder)
                Button(texts.useSymbolName) {
                    symbol = typed
                    isOpen = false
                }
                .disabled(!typedIsValid)
            }
            Button(texts.noSymbol) {
                symbol = nil
                isOpen = false
            }
        }
        .padding(12)
        .frame(width: 330)
    }
}
