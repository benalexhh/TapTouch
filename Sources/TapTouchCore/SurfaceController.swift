import CoreGraphics
import Foundation

public protocol SurfaceEnvironment: PointerEnvironment {
    /// Alle Bildschirme außer dem Tap, globale Koordinaten.
    var pointerScreens: [CGRect] { get }
    func perform(_ event: KeyEvent)
    func perform(_ event: ControlEvent)
    /// Die Dash-Kachel mit diesem Index wurde angetippt.
    func triggerDashTile(_ index: Int)
    /// Eine Dash-Kachel wurde am Tap verschoben; `to` ist ihr Platz danach.
    func moveDashTile(from: Int, to: Int)
}

/// Entscheidet je nach Ansicht, was mit den Fingern geschieht: Leiste,
/// Touchpad oder der bisherige Touch-Bildschirm (Ansicht „Desktop“).
public final class SurfaceController {
    public private(set) var mode: SurfaceMode
    public var isEnabled = true {
        didSet {
            screenPipeline.isEnabled = isEnabled
            if !isEnabled { cancel() }
        }
    }
    /// Der Mac ist gesperrt: Das Tap löst nichts aus. Finger, die beim Sperren oder
    /// Entsperren aufliegen, tun nichts mehr, bis sie abheben.
    public var isLocked = false {
        didSet {
            guard isLocked != oldValue else { return }
            let pressedBefore = chrome.pressed
            resetTouchState()
            notifyIfPressedChanged(from: pressedBefore)
        }
    }
    /// Ansicht oder Hervorhebung hat sich geändert.
    public var onChange: (() -> Void)?
    /// Die bisherige Touch-Logik für die Ansicht „Desktop“.
    public let screenPipeline: TouchPipeline
    /// Die Bildschirmtastatur; zum Zeichnen lesbar (gedrückte Tasten, aktive Sondertasten).
    public private(set) var keyboard: KeyboardState
    /// Die Steuerung; zum Zeichnen lesbar (gedrückte Elemente).
    public private(set) var controls = ControlState()
    /// Dash; zum Zeichnen lesbar (gedrückte Kacheln).
    public private(set) var dash = ControlState(layout: .dash)

    private let environment: SurfaceEnvironment
    private let acceleration: PointerAcceleration
    private var router = TouchRouter()
    private var chrome = ChromeTapDetector()
    private var touchpad: TouchpadRecognizer
    /// Wohin der Zurück-Knopf führt.
    private var lastSurfaceMode: SurfaceMode

    private var contentFingersDown = false
    /// Die laufende Touchpad-Berührung wird bis zum Abheben verworfen.
    private var ignoringContent = false
    /// Tap-Bildschirm, wie er beim Beginn der Touchpad-Berührung war.
    private var boundsAtTouchBegin: CGRect?
    /// Zeitpunkt des Aufsetzens bzw. der letzten ausgeführten Zeigerbewegung.
    private var lastContentTime: TimeInterval?
    /// Um zu merken, wenn die geltende Ansicht ohne `setMode` wechselt (Monitor kommt oder geht).
    private var lastEffectiveMode: SurfaceMode?
    /// Noch nicht gesendeter Bruchteil eines Punkts beim Scrollen.
    private var scrollRemainder = CGVector.zero

    public init(environment: SurfaceEnvironment, mode: SurfaceMode = .touchpad,
                acceleration: PointerAcceleration = PointerAcceleration(),
                touchpadConfig: TouchpadConfig = TouchpadConfig(), gestureConfig: GestureConfig = GestureConfig(),
                keyboardConfig: KeyboardConfig = KeyboardConfig()) {
        self.environment = environment
        self.keyboard = KeyboardState(config: keyboardConfig)
        self.mode = mode
        self.lastSurfaceMode = mode == .screen ? .touchpad : mode
        self.acceleration = acceleration
        self.touchpad = TouchpadRecognizer(config: touchpadConfig)
        self.screenPipeline = TouchPipeline(environment: environment, config: gestureConfig)
    }

    /// Die Ansicht, die tatsächlich gilt: `.screen`, wenn es keinen anderen
    /// Bildschirm gibt, auf dem der Zeiger sein könnte.
    public var effectiveMode: SurfaceMode {
        environment.pointerScreens.isEmpty ? .screen : mode
    }

    public var pressedRegion: SurfaceRegion? { chrome.pressed }

    /// Zeit-Ticks brauchen die Bild-Pipeline und die Tastenwiederholung.
    public var needsTicks: Bool {
        screenPipeline.needsTicks || keyboard.needsTicks || controls.needsTicks || dash.needsTicks
    }

    public func handle(contacts: [TouchContact], time: TimeInterval) {
        if isLocked {
            // Die Finger nur vormerken und verwerfen, damit sie auch nach dem Entsperren nichts tun.
            _ = router.route(contacts, layout: SurfaceLayout(mode: effectiveMode))
            router.discardCurrentTouches()
            return
        }
        let current = effectiveMode
        if let last = lastEffectiveMode, last != current {
            // Ein anderer Bildschirm ist gekommen oder gegangen: wie ein Ansichtswechsel behandeln.
            resetTouchState()
            onChange?()
        }
        lastEffectiveMode = current
        let layout = SurfaceLayout(mode: current)
        let routed = router.route(contacts, layout: layout)

        // Leiste und Zurück-Knopf gibt es nur, wenn die Oberfläche zu sehen ist.
        let surfaceVisible = isEnabled && environment.tapDisplayBounds != nil
        let pressedBefore = chrome.pressed
        let tapped: SurfaceRegion?
        if current == .keyboard, !keyboard.pressedKeyIDs.isEmpty {
            // Solange eine Taste gedrückt ist, reagiert die Leiste nicht: Finger, die dort
            // liegen oder landen, tun nichts mehr, bis sie abheben.
            router.discard(ids: Set(routed.chrome.map(\.contact.id)))
            chrome.reset()
            tapped = nil
        } else {
            tapped = chrome.update(surfaceVisible ? routed.chrome : [], layout: layout)
        }
        switch tapped {
        case .tab(let target):
            if target == mode {
                // Tipp auf den aktuellen Reiter: Die Ansicht bleibt, aber dieses Paket erreicht die
                // Inhaltsfläche nicht mehr. Ohne Aufräumen bliebe ein zugleich abgehobener Finger
                // dort als „liegt noch auf“ zurück.
                resetTouchState()
            } else {
                setMode(target)
            }
            notifyIfPressedChanged(from: pressedBefore)
            return
        case .backButton:
            showSurface()
            notifyIfPressedChanged(from: pressedBefore)
            return
        case .content, nil:
            break
        }
        notifyIfPressedChanged(from: pressedBefore)

        // Für das Abheben einer Kachel zählt jeder Finger außerhalb der Inhaltsfläche als zweiter.
        let otherFingersDown = !routed.chrome.isEmpty || !routed.outside.isEmpty

        if current == .screen {
            screenPipeline.handle(contacts: routed.outside, time: time)
        }
        if current == .touchpad {
            handleTouchpad(routed.content, time: time)
        }
        if current == .keyboard {
            handleKeyboard(routed.content, time: time)
        }
        if current == .keys {
            handleControls(routed.content, time: time, otherFingersDown: otherFingersDown)
        }
        if current == .dashboards {
            handleDash(routed.content, time: time, otherFingersDown: otherFingersDown)
        }
    }

    public func tick(time: TimeInterval) {
        guard !isLocked else { return }
        screenPipeline.tick(time: time)
        if effectiveMode == .keyboard {
            let before = keyboardSnapshot
            keyboard.tick(time: time).forEach(environment.perform)
            notifyIfKeyboardChanged(from: before)
        }
        if effectiveMode == .keys {
            let before = controlsSnapshot
            controls.tick(time: time).forEach(environment.perform)
            notifyIfControlsChanged(from: before)
        }
        if effectiveMode == .dashboards {
            // Dash hat nichts zu wiederholen; die Zeit lässt nur die Hervorhebung auslaufen.
            let before = dashSnapshot
            _ = dash.tick(time: time)
            notifyIfDashChanged(from: before)
        }
    }

    public func setMode(_ newMode: SurfaceMode) {
        guard newMode != mode else { return }
        resetTouchState()
        if newMode != .screen { lastSurfaceMode = newMode }
        mode = newMode
        lastEffectiveMode = effectiveMode
        onChange?()
    }

    /// So viele Kacheln hat die aktuelle Belegung.
    public func setControlTileCount(_ count: Int) {
        controls.tileCount = count
    }

    /// `false`, solange sich die Reihenfolge der Steuerung nicht speichern ließe.
    public func setControlReorderEnabled(_ enabled: Bool) {
        controls.allowsReorder = enabled
    }

    /// Die Kacheln der Steuerung haben gewechselt: Ein aufliegender Finger löst nichts mehr aus.
    public func controlTilesChanged() {
        let before = controlsSnapshot
        controls.cancel()
        notifyIfControlsChanged(from: before)
    }

    /// So viele Kurzbefehle zeigt Dash gerade.
    public func setDashTileCount(_ count: Int) {
        dash.tileCount = count
    }

    /// Die Dash-Kacheln haben gewechselt: Ein Finger, der gerade aufliegt, löst nichts mehr aus.
    public func dashTilesChanged() {
        let before = dashSnapshot
        dash.cancel()
        notifyIfDashChanged(from: before)
    }

    /// Zurück zur zuletzt benutzten Ansicht außer „Desktop“.
    public func showSurface() {
        setMode(lastSurfaceMode)
    }

    /// Bildschirm weg, Touch aus, App endet: gedrückte Tasten loslassen.
    public func cancel() {
        releaseEverything()
        ignoringContent = contentFingersDown
    }

    /// Das Tap wurde abgesteckt: Es kommt kein „alle Finger oben“ mehr.
    public func deviceDisconnected() {
        let pressedBefore = chrome.pressed
        releaseEverything()
        keyboard.forgetFingers()
        controls.forgetFingers()
        dash.forgetFingers()
        router.reset()
        chrome.reset()
        screenPipeline.deviceDisconnected()
        contentFingersDown = false
        ignoringContent = false
        notifyIfPressedChanged(from: pressedBefore)
    }

    /// Gedrückte Tasten loslassen; aufliegende Finger gehören zur alten Ansicht und tun
    /// nichts mehr, bis sie abheben.
    private func resetTouchState() {
        releaseEverything()
        // Der Verteiler verwirft die aufliegenden Finger; die Tastatur sähe ihr Abheben nie.
        keyboard.forgetFingers()
        controls.forgetFingers()
        dash.forgetFingers()
        router.discardCurrentTouches()
        chrome.reset()
        screenPipeline.deviceDisconnected()
        contentFingersDown = false
        ignoringContent = false
    }

    // MARK: Touchpad

    private func handleTouchpad(_ contacts: [TouchContact], time: TimeInterval) {
        guard passesContentGate(contacts, time: time, blockedByPhysicalButton: true) else { return }

        // Das Tempo wird über die Zeit seit dem Aufsetzen bzw. der letzten Bewegung gemessen.
        // Der erste Schritt trägt die ganze Strecke seit dem Aufsetzen; über nur ein Paket
        // gerechnet, erschiene er viel zu schnell und der Zeiger spränge.
        let actions = touchpad.update(contacts: contacts, time: time)
        let interval = lastContentTime.map { time - $0 } ?? 0
        if actions.contains(where: { if case .move = $0 { true } else { false } }) {
            lastContentTime = time
        }
        perform(actions, interval: interval)
    }

    private func perform(_ actions: [TouchpadAction], interval: TimeInterval) {
        for action in actions {
            switch action {
            case .move(let dx, let dy):
                let delta = acceleration.pointerDelta(dx: dx, dy: dy, dt: interval)
                let target = PointerConfinement.move(from: environment.pointerLocation, by: delta,
                                                     within: environment.pointerScreens,
                                                     avoiding: environment.tapDisplayBounds)
                environment.perform(.move(to: target))
            case .buttonDown(let button, let count):
                environment.perform(.buttonDown(button, at: pointerOnAllowedScreen, clickCount: count))
            case .buttonUp(let button, let count):
                environment.perform(.buttonUp(button, at: pointerOnAllowedScreen, clickCount: count))
            case .scroll(let dx, let dy):
                // Ganze Punkte senden, den Rest aufheben: sonst ginge langsames Scrollen verloren.
                let total = CGVector(
                    dx: scrollRemainder.dx + dx * acceleration.padSize.width * acceleration.minGain,
                    dy: scrollRemainder.dy + dy * acceleration.padSize.height * acceleration.minGain)
                let whole = CGVector(dx: total.dx.rounded(.towardZero), dy: total.dy.rounded(.towardZero))
                scrollRemainder = CGVector(dx: total.dx - whole.dx, dy: total.dy - whole.dy)
                if whole != .zero {
                    environment.perform(.scroll(delta: whole, at: pointerOnAllowedScreen))
                }
            }
        }
    }

    // MARK: Tastatur

    private func handleKeyboard(_ contacts: [TouchContact], time: TimeInterval) {
        // Eine gedrückte echte Maustaste stört das Tippen nicht.
        guard passesContentGate(contacts, time: time, blockedByPhysicalButton: false) else { return }
        let before = keyboardSnapshot
        keyboard.update(contacts: contacts, time: time).forEach(environment.perform)
        notifyIfKeyboardChanged(from: before)
    }

    private var keyboardSnapshot: [Set<AnyHashable>] {
        [Set(keyboard.pressedKeyIDs.map(AnyHashable.init)), Set(keyboard.heldModifiers.map(AnyHashable.init)),
         Set(keyboard.armedModifiers.map(AnyHashable.init)), [AnyHashable(keyboard.isCapsLockOn)]]
    }

    private func notifyIfKeyboardChanged(from before: [Set<AnyHashable>]) {
        if keyboardSnapshot != before { onChange?() }
    }

    // MARK: Steuerung

    private func handleControls(_ contacts: [TouchContact], time: TimeInterval, otherFingersDown: Bool) {
        guard passesContentGate(contacts, time: time, blockedByPhysicalButton: false) else { return }
        let before = controlsSnapshot
        controls.update(contacts: contacts, time: time, otherFingersDown: otherFingersDown).forEach(environment.perform)
        notifyIfControlsChanged(from: before)
    }

    // MARK: Dash

    private func handleDash(_ contacts: [TouchContact], time: TimeInterval, otherFingersDown: Bool) {
        guard passesContentGate(contacts, time: time, blockedByPhysicalButton: false) else { return }
        let before = dashSnapshot
        for event in dash.update(contacts: contacts, time: time, otherFingersDown: otherFingersDown) {
            switch event {
            case .tileTriggered(let index): environment.triggerDashTile(index)
            case .tileMoved(let from, let to): environment.moveDashTile(from: from, to: to)
            case .volumeChanged, .muteToggled, .mediaKey: break
            }
        }
        notifyIfDashChanged(from: before)
    }

    /// Was die Zeichnung von einem Kachel-Raster braucht: gedrückte Elemente und die abgehobene Kachel.
    private struct TileSnapshot: Equatable {
        let pressed: Set<ControlElement>
        let drag: TileDrag?
    }

    private var controlsSnapshot: TileSnapshot { TileSnapshot(pressed: controls.pressed, drag: controls.drag) }
    private var dashSnapshot: TileSnapshot { TileSnapshot(pressed: dash.pressed, drag: dash.drag) }

    private func notifyIfDashChanged(from before: TileSnapshot) {
        if dashSnapshot != before { onChange?() }
    }

    private func notifyIfControlsChanged(from before: TileSnapshot) {
        if controlsSnapshot != before { onChange?() }
    }

    // MARK: Gemeinsames

    /// Sperren für Berührungen der Inhaltsfläche. `false`: Diese Berührung wird nicht verarbeitet.
    private func passesContentGate(_ contacts: [TouchContact], time: TimeInterval,
                                   blockedByPhysicalButton: Bool) -> Bool {
        let touchBegins = !contacts.isEmpty && !contentFingersDown
        contentFingersDown = !contacts.isEmpty

        if touchBegins {
            scrollRemainder = .zero
            lastContentTime = time
            let buttonBlocks = blockedByPhysicalButton && environment.isPhysicalButtonDown
            if isEnabled, !buttonBlocks, let bounds = environment.tapDisplayBounds {
                boundsAtTouchBegin = bounds
            } else {
                ignoringContent = true
            }
        }
        if ignoringContent {
            if contacts.isEmpty {
                ignoringContent = false
                // Die verworfene Berührung ist vorbei; ihre Finger-IDs dürfen wieder tippen.
                keyboard.forgetFingers()
                controls.forgetFingers()
                dash.forgetFingers()
            }
            return false
        }
        if contentFingersDown, environment.tapDisplayBounds != boundsAtTouchBegin {
            cancel()
            return false
        }
        return true
    }

    /// Wo der Zeiger steht, notfalls an den Rand eines erlaubten Bildschirms geholt.
    private var pointerOnAllowedScreen: CGPoint {
        PointerConfinement.move(from: environment.pointerLocation, by: .zero, within: environment.pointerScreens)
    }

    private func releaseEverything() {
        perform(touchpad.cancel(), interval: 0)
        screenPipeline.cancel()
        let before = keyboardSnapshot
        keyboard.releaseAll().forEach(environment.perform)
        notifyIfKeyboardChanged(from: before)
        // Die Steuerung verwirft ihre Berührungen, ohne etwas auszulösen.
        let pressedBefore = controlsSnapshot
        controls.cancel()
        notifyIfControlsChanged(from: pressedBefore)
        let dashBefore = dashSnapshot
        dash.cancel()
        notifyIfDashChanged(from: dashBefore)
    }

    private func notifyIfPressedChanged(from before: SurfaceRegion?) {
        if chrome.pressed != before { onChange?() }
    }
}
