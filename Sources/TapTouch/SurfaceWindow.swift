import AppKit
import SwiftUI
import TapTouchCore

/// Das Fenster auf dem Tap. Es zeigt nur an: Es wird nie Haupt- oder
/// Schlüsselfenster, und Eingaben kommen nie über seine Mausereignisse.
private final class SurfacePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Was die Oberfläche gerade zeigt.
private final class SurfaceModel: ObservableObject {
    @Published var mode: SurfaceMode = .touchpad
    @Published var pressed: SurfaceRegion?
    /// Tastatur: gedrückte Tasten und aktive Sondertasten.
    @Published var pressedKeys: Set<Int> = []
    @Published var pressedKeyModifiers: [Int: Set<KeyModifier>] = [:]
    @Published var heldModifiers: Set<KeyModifier> = []
    @Published var armedModifiers: Set<KeyModifier> = []
    @Published var isCapsLockOn = false
    /// Zählt hoch, wenn die Tastaturbelegung wechselt, damit neu gezeichnet wird.
    @Published var labelsVersion = 0
    /// Steuerung.
    @Published var tiles: [TileDisplay] = []
    @Published var pressedControls: Set<ControlElement> = []
    @Published var volume: Double?
    @Published var isMuted = false
    @Published var flashingTiles: Set<Int> = []
    @Published var failedTiles: Set<Int> = []
    /// Dash. Rückmeldungen hängen an der Kennung des Kurzbefehls, nicht an der Stelle.
    @Published var dashShortcuts: [ShortcutInfo] = []
    @Published var pressedDash: Set<ControlElement> = []
    /// Die gerade abgehobene Kachel, je Ansicht.
    @Published var controlsDrag: TileDrag?
    @Published var dashDrag: TileDrag?
    @Published var flashingDash: Set<String> = []
    @Published var failedDash: Set<String> = []
    @Published var runningDash: Set<String> = []
}

/// Inhaltsebene: der echte Schreibtisch hinter dem Fenster, vom System weichgezeichnet.
/// So erscheint immer das tatsächliche Hintergrundbild, auch ein bewegtes; macOS gibt
/// dessen Datei nicht heraus (für „Aerial“-Hintergründe meldet es nur ein Standardbild).
private struct DesktopBackdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.material = .fullScreenUI
        // Das Fenster ist nie aktiv; ohne dies zeichnete macOS die Fläche blass.
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

final class SurfaceWindowController {
    private let controller: SurfaceController
    private let model = SurfaceModel()
    private var panel: SurfacePanel
    /// Das Fenster war versteckt, weil der Tap-Bildschirm fehlte oder Touch aus war.
    private var wasHidden = true
    private let labels = KeyLabelProvider()
    private let runner: ControlRunner
    private let dashStore: DashStore
    /// Die Belegung, die gerade gezeichnet wird.
    private var shownTiles: [ControlTile] = []
    /// Die Seite, die gerade gezeichnet wird.
    private var shownPages = ControlPages()
    /// Symbole von Webseiten für die Abzeichen der Kürzel-Kacheln.
    private let icons = SiteIconStore()

    init(controller: SurfaceController, runner: ControlRunner, dashStore: DashStore) {
        self.controller = controller
        self.runner = runner
        self.dashStore = dashStore
        panel = Self.makePanel(model: model, labels: labels)
        labels.onChange = { [weak self] in self?.model.labelsVersion += 1 }

        runner.volume.onChange = { [weak self] in self?.refreshVolume() }
        runner.onFeedback = { [weak self] index, error in self?.showFeedback(tile: index, failed: error != nil) }
        runner.onRunningChange = { [weak self] in
            guard let self else { return }
            self.model.runningDash = self.runner.runningShortcuts
        }
        dashStore.observe { [weak self] in self?.reloadDash() }
        // Ein Symbol ist angekommen: nur die Kacheln neu zeichnen, keinen Finger abbrechen.
        icons.onChange = { [weak self] in self?.buildTiles() }
        refreshVolume()
        reloadTiles()
        reloadDash()
    }

    private static func makePanel(model: SurfaceModel, labels: KeyLabelProvider) -> SurfacePanel {
        let panel = SurfacePanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        // Durchsichtig: Hinter der Oberfläche liegt der echte Schreibtisch des Tap.
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // Echte Klicks (Maus, die sich aufs Tap verirrt) werden geschluckt, nicht durchgereicht.
        panel.ignoresMouseEvents = false
        panel.contentView = NSHostingView(rootView: SurfaceView(model: model, labels: labels))
        return panel
    }

    /// Zeigt, versteckt und platziert das Fenster passend zu Ansicht und Tap-Bildschirm.
    func refresh(tapDisplay: DisplayFinder.State, enabled: Bool) {
        guard enabled, case .found(let bounds) = tapDisplay else {
            panel.orderOut(nil)
            wasHidden = true
            return
        }
        if wasHidden {
            // Der Tap-Bildschirm ist (wieder) da. Ein Fenster, das einen verschwundenen Bildschirm
            // überlebt hat, verliert die Unschärfe hinter sich: Der Schreibtisch scheint dann
            // scharf durch und die Schrift ist kaum lesbar. Deshalb jedes Mal ein frisches Fenster.
            wasHidden = false
            panel.close()
            panel = Self.makePanel(model: model, labels: labels)
        }
        let mode = controller.effectiveMode
        // Der Zustand wird ohne Animation gesetzt. Welche Teile gleiten oder ausklingen,
        // legt die Zeichnung je Element fest; so wechselt die Ansicht selbst sofort.
        if model.mode != mode { model.mode = mode }
        if model.pressed != controller.pressedRegion { model.pressed = controller.pressedRegion }
        if model.pressedKeys != controller.keyboard.pressedKeyIDs { model.pressedKeys = controller.keyboard.pressedKeyIDs }
        if model.pressedKeyModifiers != controller.keyboard.pressedKeyModifiers {
            model.pressedKeyModifiers = controller.keyboard.pressedKeyModifiers
        }
        if model.pressedControls != controller.controls.pressed { model.pressedControls = controller.controls.pressed }
        if model.pressedDash != controller.dash.pressed { model.pressedDash = controller.dash.pressed }
        if model.controlsDrag != controller.controls.drag { model.controlsDrag = controller.controls.drag }
        if model.dashDrag != controller.dash.drag { model.dashDrag = controller.dash.drag }
        if model.heldModifiers != controller.keyboard.heldModifiers { model.heldModifiers = controller.keyboard.heldModifiers }
        if model.armedModifiers != controller.keyboard.armedModifiers { model.armedModifiers = controller.keyboard.armedModifiers }
        if model.isCapsLockOn != controller.keyboard.isCapsLockOn { model.isCapsLockOn = controller.keyboard.isCapsLockOn }

        // In der Ansicht „Desktop“ bleibt nur der Zurück-Knopf stehen.
        var target = bounds
        if mode == .screen, let button = SurfaceLayout(mode: .screen).frame(of: .backButton) {
            target = CGRect(x: bounds.minX + button.minX * bounds.width,
                            y: bounds.minY + button.minY * bounds.height,
                            width: button.width * bounds.width,
                            height: button.height * bounds.height)
        }
        let frame = Self.cocoaRect(fromGlobal: target)
        if panel.frame != frame {
            panel.setFrame(frame, display: true)
        }
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    /// Die Belegung der Kacheln oder die offene Seite hat sich geändert.
    func reloadTiles() {
        let tiles = runner.config.tiles
        let pages = runner.pages
        let slots = runner.slotCount
        controller.setControlTileCount(slots)
        // Nach jedem Speichern meldet auch die Datei-Überwachung noch einmal: Ohne Änderung
        // nichts neu aufbauen, sonst würden alle Kacheln neu gezeichnet.
        guard tiles != shownTiles || pages != shownPages || model.tiles.count != slots else { return }
        if tiles != shownTiles {
            // Die Datei hat sich geändert: Seiten, deren Symbol nicht kam, dürfen es neu versuchen.
            icons.retryFailed()
        }
        buildTiles()
        icons.request(Set(tiles.flatMap(\.shortcuts).compactMap(\.site)))
        if pages != shownPages {
            // Rückmeldungen gehören zu Plätzen der alten Seite.
            model.failedTiles = []
            model.flashingTiles = []
        }
        shownTiles = tiles
        shownPages = pages
        // Ein Finger, der gerade auf einer Kachel liegt oder eine zieht, tut nichts mehr.
        controller.controlTilesChanged()
    }

    /// Baut die Kacheln der Ansicht aus Belegung und offener Seite.
    private func buildTiles() {
        let tiles = runner.config.tiles
        let pages = runner.pages
        if let open = pages.openTile(in: tiles), case .app(let bundleID) = tiles[open].action {
            // Seite eines Programms: Zurück, dann seine Kürzel in der Reihenfolge der Datei.
            let back = TileDisplay(id: "zurück|\(bundleID)", title: displayTitle(tiles[open]), icon: nil,
                                   symbol: "chevron.backward")
            // Nur was auf der aktuellen Webseite zu sehen ist. Die Kennung hängt an der Stelle in
            // der Datei, damit Kacheln beim Ein- und Ausblenden nicht ihre Identität tauschen.
            let shortcuts = tiles[open].shortcuts
            model.tiles = [back] + runner.visibleShortcutIndices.filter { shortcuts.indices.contains($0) }.map { index in
                let tile = shortcuts[index]
                return TileDisplay(id: "kürzel|\(bundleID)|\(index)", title: displayTitle(tile), icon: nil,
                            symbol: tile.symbol ?? defaultPageSymbol(for: tile), badge: tile.site.flatMap(icons.image(for:)))
            }
        } else {
            // Gleiche Kacheln (zweimal dieselbe Aktion mit demselben Titel) über ihre Nummer unterscheiden.
            var seen: [String: Int] = [:]
            model.tiles = tiles.map { tile in
                let key = "\(tile.title ?? "")|\(tile.action)"
                seen[key, default: 0] += 1
                let id = "\(key)#\(seen[key] ?? 1)"
                var icon: NSImage?
                if case .app(let bundleID) = tile.action,
                   let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                    icon = NSWorkspace.shared.icon(forFile: url.path)
                }
                return TileDisplay(id: id, title: displayTitle(tile), icon: icon, symbol: tile.symbol ?? "square.grid.2x2")
            }
        }
    }

    /// Die Kacheln von Dash haben sich geändert.
    private func reloadDash() {
        let visible = dashStore.visible
        controller.setDashTileCount(visible.count)
        guard visible != model.dashShortcuts else { return }
        model.dashShortcuts = visible
        // Ein Finger, der gerade auf einer Kachel liegt, löst nichts mehr aus.
        controller.dashTilesChanged()
    }

    /// Eine Dash-Kachel wurde angetippt: Kurzbefehl starten und Rückmeldung zeigen.
    func triggerDashTile(_ index: Int) {
        let visible = dashStore.visible
        guard visible.indices.contains(index) else { return }
        let shortcut = visible[index]
        // Läuft er schon, startet nichts: dann auch nicht aufleuchten.
        guard !runner.runningShortcuts.contains(shortcut.id) else { return }
        flash(shortcut.id, in: \.flashingDash, for: 0.12)
        runner.runShortcut(shortcut) { [weak self] error in
            if error != nil { self?.flash(shortcut.id, in: \.failedDash, for: 0.7) }
        }
    }

    private func flash(_ id: String, in set: ReferenceWritableKeyPath<SurfaceModel, Set<String>>, for duration: TimeInterval) {
        model[keyPath: set].insert(id)
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            self?.model[keyPath: set].remove(id)
        }
    }

    private func refreshVolume() {
        model.volume = runner.volume.volume
        model.isMuted = runner.volume.isMuted
    }

    /// Ausgelöst: kurz nachleuchten. Fehlgeschlagen: rot blinken.
    private func showFeedback(tile index: Int, failed: Bool) {
        if failed {
            model.failedTiles.insert(index)
        } else {
            model.flashingTiles.insert(index)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (failed ? 0.7 : 0.12)) { [weak self] in
            self?.model.failedTiles.remove(index)
            self?.model.flashingTiles.remove(index)
        }
    }

    /// `CGDisplayBounds` hat den Ursprung oben links am Hauptbildschirm, AppKit unten links.
    private static func cocoaRect(fromGlobal rect: CGRect) -> NSRect {
        let primaryHeight = CGDisplayBounds(CGMainDisplayID()).height
        return NSRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}

// MARK: Zeichnen

/// Alle Maße hängen an der Fenstergröße, damit die Oberfläche bei jeder
/// Auflösung des Tap gleich groß erscheint.
private struct SurfaceView: View {
    @ObservedObject var model: SurfaceModel
    let labels: KeyLabelProvider
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            if model.mode == .screen {
                backButton(size: size)
            } else {
                ZStack(alignment: .topLeading) {
                    background(size: size)
                    content(size: size)
                    if model.mode == .keyboard {
                        KeyboardView(size: size, pressedKeys: model.pressedKeys,
                                     pressedKeyModifiers: model.pressedKeyModifiers,
                                     heldModifiers: model.heldModifiers, armedModifiers: model.armedModifiers,
                                     isCapsLockOn: model.isCapsLockOn, labels: labels)
                            .id(model.labelsVersion)
                    }
                    if model.mode == .keys {
                        ControlsView(size: size, tiles: model.tiles, pressed: model.pressedControls,
                                     volume: model.volume, isMuted: model.isMuted,
                                     flashing: model.flashingTiles, failed: model.failedTiles,
                                     drag: model.controlsDrag)
                    }
                    if model.mode == .dashboards {
                        DashView(size: size,
                                 tiles: model.dashShortcuts.map {
                                     TileDisplay(id: $0.id, title: $0.name, icon: nil, symbol: "bolt.fill")
                                 },
                                 pressed: model.pressedDash,
                                 flashing: indices(of: model.flashingDash),
                                 failed: indices(of: model.failedDash),
                                 running: indices(of: model.runningDash),
                                 drag: model.dashDrag)
                    }
                    bar(size: size)
                }
            }
        }
        .ignoresSafeArea()
    }

    /// Die Stellen der Dash-Kacheln mit diesen Kennungen.
    private func indices(of ids: Set<String>) -> Set<Int> {
        Set(model.dashShortcuts.indices.filter { ids.contains(model.dashShortcuts[$0].id) })
    }

    /// Ein normiertes Rechteck aus `SurfaceLayout` in Punkten.
    private func rect(_ normalized: CGRect, in size: CGSize) -> CGRect {
        CGRect(x: normalized.minX * size.width, y: normalized.minY * size.height,
               width: normalized.width * size.width, height: normalized.height * size.height)
    }

    // MARK: Inhaltsebene (kein Glas)

    @ViewBuilder
    private func background(size: CGSize) -> some View {
        ZStack {
            DesktopBackdrop()
            Color.black.opacity(colorScheme == .dark ? 0.30 : 0.15)
        }
        .frame(width: size.width, height: size.height)
    }

    private func content(size: CGSize) -> some View {
        let height = size.height * (1 - SurfaceLayout.barHeight)
        return ZStack {
            if model.mode == .touchpad {
                RoundedRectangle(cornerRadius: size.height * 0.04)
                    .stroke(Color.primary.opacity(0.22), lineWidth: max(1, size.height * 0.002))
                    .padding(size.height * 0.03)
            }
        }
        .frame(width: size.width, height: height)
    }

    // MARK: Funktionsebene (Glas)

    @ViewBuilder
    private func bar(size: CGSize) -> some View {
        let layout = SurfaceLayout(mode: model.mode)
        if let capsuleFrame = layout.capsuleFrame {
            let capsule = rect(capsuleFrame, in: size)
            let inset = capsule.height * 0.10

            GlassEffectContainer {
                Color.clear
                    .frame(width: capsule.width, height: capsule.height)
                    .glassEffect(.regular, in: Capsule())
                    .position(x: capsule.midX, y: capsule.midY)
            }

            // Markierung der aktiven Ansicht: eine einzige Fläche, deren Platz sich ändert,
            // dadurch gleitet sie beim Umschalten.
            if let frame = layout.frame(of: .tab(model.mode)) {
                let segment = rect(frame, in: size)
                Capsule()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.22 : 0.12))
                    .frame(width: segment.width - 2 * inset, height: segment.height - 2 * inset)
                    .position(x: segment.midX, y: segment.midY)
                    // Nur die Markierung gleitet.
                    .animation(.spring(duration: 0.35), value: model.mode)
            }

            ForEach(SurfaceMode.allCases, id: \.self) { tab in
                if let frame = layout.frame(of: .tab(tab)) {
                    let segment = rect(frame, in: size)
                    let isActive = tab == model.mode
                    let isPressed = model.pressed == .tab(tab)
                    ZStack {
                        Capsule()
                            .fill(Color.white.opacity(isPressed ? 0.55 : 0))
                            .frame(width: segment.width - 2 * inset, height: segment.height - 2 * inset)
                        Text(texts.title(for: tab))
                            .font(.system(size: segment.height * 0.36, weight: isActive ? .semibold : .regular))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, inset)
                            .foregroundStyle(isActive || isPressed ? Color.primary : Color.secondary)
                    }
                    .frame(width: segment.width, height: segment.height)
                    .scaleEffect(isPressed ? 0.92 : 1)
                    // Sofort aufleuchten, nach dem Abheben ausklingen: Der Finger verdeckt die
                    // Stelle, das Nachleuchten muss ihn überdauern.
                    .animation(isPressed ? nil : .easeOut(duration: 0.6), value: isPressed)
                    .position(x: segment.midX, y: segment.midY)
                }
            }
        }
    }

    /// Ansicht „Desktop“: ein rundes Stück Glas über dem echten Schreibtisch.
    private func backButton(size: CGSize) -> some View {
        let diameter = min(size.width, size.height) * 0.86
        let isPressed = model.pressed == .backButton
        return Image(systemName: "rectangle.on.rectangle")
            .font(.system(size: diameter * 0.42, weight: .medium))
            .foregroundStyle(.primary)
            .frame(width: diameter, height: diameter)
            .glassEffect(.regular, in: Circle())
            .scaleEffect(isPressed ? 0.90 : 1)
            .animation(isPressed ? nil : .easeOut(duration: 0.3), value: isPressed)
            .frame(width: size.width, height: size.height)
    }
}
