import SwiftUI
import TapTouchCore

/// Was eine Kachel zeigt.
struct TileDisplay: Identifiable {
    /// Bleibt beim Umordnen dieselbe, damit die Kachel an ihren neuen Platz gleitet, statt
    /// dass ein Platz seinen Inhalt wechselt.
    let id: String
    let title: String
    /// Symbol der App, falls die Kachel eine App startet.
    let icon: NSImage?
    /// Sonst ein Symbol aus Apples Symbolsatz.
    let symbol: String
    /// Das Symbol der Webseite, zu der ein Kürzel gehört: klein oben rechts.
    var badge: NSImage?
}

/// Eine Glas-Kachel, wie Steuerung und Dash sie zeichnen.
struct GlassTile: View {
    /// In Punkten, innerhalb der Oberfläche.
    let frame: CGRect
    let tile: TileDisplay
    let isPressed: Bool
    /// Gerade ausgelöst: leuchtet nach.
    let isFlashing: Bool
    /// Die Aktion ist fehlgeschlagen.
    let hasFailed: Bool
    /// Die Aktion läuft noch.
    var isRunning = false
    /// Abgehoben und unter dem Finger: größer, mit Schatten, über den anderen.
    var isLifted = false

    var body: some View {
        let corner = frame.height * 0.2
        ZStack {
            Color.white.opacity(isPressed || isFlashing ? 0.5 : 0)
            Color.red.opacity(hasFailed ? 0.6 : 0)
            VStack(spacing: frame.height * 0.07) {
                if let icon = tile.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: frame.height * 0.46, height: frame.height * 0.46)
                } else {
                    Image(systemName: tile.symbol)
                        .font(.system(size: frame.height * 0.30, weight: .medium))
                        .symbolEffect(.pulse, options: .repeating, isActive: isRunning)
                        .frame(height: frame.height * 0.46)
                }
                Text(tile.title)
                    .font(.system(size: frame.height * 0.14, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, frame.width * 0.06)
            }
            .foregroundStyle(.primary)
        }
        .frame(width: frame.width, height: frame.height)
        .overlay(alignment: .topTrailing) {
            if let badge = tile.badge {
                Image(nsImage: badge)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: frame.height * 0.2, height: frame.height * 0.2)
                    .clipShape(RoundedRectangle(cornerRadius: frame.height * 0.045))
                    .padding(frame.height * 0.08)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: corner))
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: corner))
        .scaleEffect(isLifted ? 1.1 : (isPressed ? 0.95 : 1))
        .shadow(color: .black.opacity(isLifted ? 0.35 : 0), radius: frame.height * 0.12, y: frame.height * 0.05)
        .animation(isPressed ? nil : .easeOut(duration: 0.35), value: isPressed)
        .animation(.easeOut(duration: 0.18), value: isLifted)
        .animation(.easeOut(duration: 0.35), value: isFlashing)
        .animation(.easeOut(duration: 0.5), value: hasFailed)
        .position(x: frame.midX, y: frame.midY)
        // Nachbarn gleiten auf ihren neuen Platz; die abgehobene Kachel folgt dem Finger sofort.
        .animation(isLifted ? nil : .easeOut(duration: 0.2), value: frame)
        .zIndex(isLifted ? 1 : 0)
    }
}

/// Wo die Kacheln eines Rasters stehen, während eine von ihnen gezogen wird.
struct TileArrangement {
    let drag: TileDrag?
    /// Größe der Oberfläche in Punkten.
    let size: CGSize
    /// Der Platz einer Kachel im Raster, in Punkten.
    let slotFrame: (Int) -> CGRect

    func isLifted(_ index: Int) -> Bool { drag?.from == index }

    /// Die Kacheln mit ihrem Platz, in einer Reihenfolge, die sich beim Umordnen nicht ändert.
    /// Im Glas-Verbund zeichnet macOS alle Flächen neu, sobald sich die Reihenfolge der
    /// Ansichten ändert; die Kacheln blinkten dann beim Ablegen. Deshalb wechseln beim
    /// Umordnen nur die Plätze, nie die Reihenfolge der Ansichten.
    static func stableOrder(_ tiles: [TileDisplay]) -> [(index: Int, tile: TileDisplay)] {
        tiles.enumerated().map { (index: $0.offset, tile: $0.element) }.sorted { $0.tile.id < $1.tile.id }
    }

    /// Die abgehobene Kachel liegt unter dem Finger; die übrigen rücken so, dass am Ziel eine Lücke bleibt.
    func frame(of index: Int) -> CGRect {
        guard let drag else { return slotFrame(index) }
        if index == drag.from {
            let home = slotFrame(index)
            let x = min(max(drag.x * size.width, home.width / 2), size.width - home.width / 2)
            let y = min(max(drag.y * size.height, home.height / 2), size.height - home.height / 2)
            return CGRect(x: x - home.width / 2, y: y - home.height / 2, width: home.width, height: home.height)
        }
        // Platz in der Reihenfolge ohne die gezogene Kachel, dann die Lücke am Ziel überspringen.
        let withoutDragged = index > drag.from ? index - 1 : index
        return slotFrame(withoutDragged >= drag.target ? withoutDragged + 1 : withoutDragged)
    }
}
