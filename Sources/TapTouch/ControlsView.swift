import SwiftUI
import TapTouchCore

/// Zeichnet die Steuerung. Die Geometrie kommt aus `ControlLayout`, dieselbe,
/// mit der Berührungen ausgewertet werden.
struct ControlsView: View {
    let size: CGSize
    let tiles: [TileDisplay]
    let pressed: Set<ControlElement>
    /// `nil`: Das Ausgabegerät hat keine Lautstärkeregelung.
    let volume: Double?
    let isMuted: Bool
    /// Gerade ausgelöste Kacheln leuchten nach.
    let flashing: Set<Int>
    /// Kacheln, deren Aktion fehlgeschlagen ist.
    let failed: Set<Int>
    /// Die gerade abgehobene Kachel.
    var drag: TileDrag?

    private let layout = ControlLayout.standard

    var body: some View {
        ZStack(alignment: .topLeading) {
            GlassEffectContainer {
                ZStack(alignment: .topLeading) {
                    button(.mute, symbol: isMuted || volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    volumeSlider
                    button(.media(.brightnessDown), symbol: "sun.min.fill")
                    button(.media(.brightnessUp), symbol: "sun.max.fill")
                    button(.media(.previous), symbol: "backward.fill")
                    button(.media(.playPause), symbol: "playpause.fill")
                    button(.media(.next), symbol: "forward.fill")
                }
            }
            // Die Kacheln liegen bewusst nicht im Glas-Verbund: Dort baut macOS Glasflächen neu
            // auf, sobald eine Kachel abgehoben oder abgelegt wird, und ganze Kacheln blendeten
            // dabei kurz aus und wieder ein (auf einer Bildschirmaufnahme gesehen).
            ForEach(TileArrangement.stableOrder(tiles), id: \.tile.id) { index, tile in
                GlassTile(frame: arrangement.frame(of: index), tile: tile,
                          isPressed: pressed.contains(.tile(index)),
                          isFlashing: flashing.contains(index), hasFailed: failed.contains(index),
                          isLifted: arrangement.isLifted(index))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private var arrangement: TileArrangement {
        TileArrangement(drag: drag, size: size) { rect(.tile($0)) }
    }

    private func rect(_ element: ControlElement) -> CGRect {
        let normalized = layout.frame(of: element)
        return CGRect(x: normalized.minX * size.width, y: normalized.minY * size.height,
                      width: normalized.width * size.width, height: normalized.height * size.height)
    }

    private func highlight(_ isOn: Bool) -> some View {
        Color.white.opacity(isOn ? 0.5 : 0)
    }

    private func button(_ element: ControlElement, symbol: String) -> some View {
        let frame = rect(element)
        let isPressed = pressed.contains(element)
        return ZStack {
            highlight(isPressed)
            Image(systemName: symbol)
                .font(.system(size: frame.height * 0.36, weight: .medium))
                .foregroundStyle(.primary)
        }
        .frame(width: frame.width, height: frame.height)
        .clipShape(RoundedRectangle(cornerRadius: frame.height * 0.3))
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: frame.height * 0.3))
        .animation(isPressed ? nil : .easeOut(duration: 0.35), value: isPressed)
        .position(x: frame.midX, y: frame.midY)
    }

    private var volumeSlider: some View {
        let frame = rect(.volume)
        // Der Griff läuft über dieselbe Strecke, über die `ControlLayout.volume(atX:)` rechnet.
        let trackStart = size.width * ControlLayout.volumeTrack.minX - frame.minX
        let trackEnd = size.width * ControlLayout.volumeTrack.maxX - frame.minX
        let knob = frame.height * 0.46
        // Stumm: Der Griff fährt ganz nach links; die Lautstärke selbst bleibt erhalten und
        // der Griff kehrt beim Aufheben an seine Stelle zurück.
        let value = isMuted ? 0 : (volume ?? 0)
        let knobX = trackStart + (trackEnd - trackStart) * value
        return ZStack(alignment: .leading) {
            Capsule()
                .fill(Color.primary.opacity(0.14))
                .frame(width: trackEnd - trackStart + knob, height: frame.height * 0.16)
                .offset(x: trackStart - knob / 2)
            Capsule()
                .fill(Color.primary.opacity(volume == nil ? 0 : 0.55))
                .frame(width: max(knobX - trackStart, 0) + knob / 2, height: frame.height * 0.16)
                .offset(x: trackStart - knob / 2)
            Circle()
                .fill(Color.white.opacity(volume == nil ? 0.25 : 0.95))
                .frame(width: knob, height: knob)
                .shadow(radius: knob * 0.08)
                .offset(x: knobX - knob / 2)
        }
        .frame(width: frame.width, height: frame.height, alignment: .leading)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: frame.height * 0.3))
        .opacity(volume == nil ? 0.5 : 1)
        .animation(.easeOut(duration: 0.25), value: isMuted)
        .position(x: frame.midX, y: frame.midY)
    }
}
