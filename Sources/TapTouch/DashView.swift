import SwiftUI
import TapTouchCore

/// Zeichnet Dash: die eingeblendeten Kurzbefehle als Kacheln. Die Geometrie kommt aus
/// `ControlLayout.dash`, dieselbe, mit der Berührungen ausgewertet werden.
struct DashView: View {
    let size: CGSize
    let tiles: [TileDisplay]
    let pressed: Set<ControlElement>
    let flashing: Set<Int>
    let failed: Set<Int>
    let running: Set<Int>
    /// Die gerade abgehobene Kachel.
    var drag: TileDrag?

    private let layout = ControlLayout.dash

    var body: some View {
        ZStack(alignment: .topLeading) {
            if tiles.isEmpty {
                VStack(spacing: size.height * 0.02) {
                    Text("Keine Kurzbefehle eingeblendet")
                        .font(.system(size: size.height * 0.06, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("Im Menü unter „Einstellungen“ auswählen.")
                        .font(.system(size: size.height * 0.04))
                        .foregroundStyle(.secondary)
                }
                .frame(width: size.width, height: size.height * (1 - SurfaceLayout.barHeight))
            } else {
                // Ohne Glas-Verbund, aus demselben Grund wie in der Steuerung.
                ForEach(TileArrangement.stableOrder(Array(tiles.prefix(layout.tileCapacity))), id: \.tile.id) { index, tile in
                    let arrangement = TileArrangement(drag: drag, size: size, slotFrame: rect)
                    GlassTile(frame: arrangement.frame(of: index), tile: tile,
                              isPressed: pressed.contains(.tile(index)),
                              isFlashing: flashing.contains(index), hasFailed: failed.contains(index),
                              isRunning: running.contains(index), isLifted: arrangement.isLifted(index))
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func rect(_ index: Int) -> CGRect {
        let normalized = layout.frame(of: .tile(index))
        return CGRect(x: normalized.minX * size.width, y: normalized.minY * size.height,
                      width: normalized.width * size.width, height: normalized.height * size.height)
    }
}
