import AppKit
import ApplicationServices
import CoreGraphics
import TapTouchCore

/// Die einzige Stelle, die Eingaben ins System schickt.
final class SystemPointer: SurfaceEnvironment {
    /// Kennzeichnet von TapTouch erzeugte Events ("TAPT").
    static let eventMarker: Int64 = 0x5441_5054

    /// Führt aus, was die Steuerung auslöst.
    let controlRunner = ControlRunner()
    private(set) var displayState: DisplayFinder.State = .notFound
    /// Alle Bildschirme außer dem Tap.
    private(set) var pointerScreens: [CGRect] = []
    private var ownButtonHeld = false
    private let source = CGEventSource(stateID: .hidSystemState)

    init() {
        refreshDisplay()
    }

    /// Nach Änderungen an Bildschirmen oder an der Auswahl von Hand aufrufen.
    func refreshDisplay() {
        let manual = UserDefaults.standard.string(forKey: "manualDisplayUUID")
        displayState = DisplayFinder.state(manualUUID: manual)
        pointerScreens = DisplayFinder.pointerScreens(manualUUID: manual)
    }

    var isTrusted: Bool { AXIsProcessTrusted() }

    // MARK: PointerEnvironment

    var tapDisplayBounds: CGRect? {
        if case .found(let bounds) = displayState { return bounds }
        return nil
    }

    var isPhysicalButtonDown: Bool {
        if ownButtonHeld { return false }
        return CGEventSource.buttonState(.hidSystemState, button: .left)
            || CGEventSource.buttonState(.hidSystemState, button: .right)
    }

    var pointerLocation: CGPoint {
        CGEvent(source: nil)?.location ?? .zero
    }

    func perform(_ event: PointerEvent) {
        guard isTrusted else { return }
        switch event {
        case .buttonDown(let button, let point, let count):
            post(.mouseMoved, at: point, button: .left)
            post(button == .left ? .leftMouseDown : .rightMouseDown, at: point, button: cgButton(button), clickCount: count)
            ownButtonHeld = true
        case .buttonUp(let button, let point, let count):
            post(button == .left ? .leftMouseUp : .rightMouseUp, at: point, button: cgButton(button), clickCount: count)
            ownButtonHeld = false
        case .drag(let point):
            post(.leftMouseDragged, at: point, button: .left, clickCount: 1)
        case .scroll(let delta, let point):
            let here = pointerLocation
            if abs(here.x - point.x) > 1 || abs(here.y - point.y) > 1 {
                post(.mouseMoved, at: point, button: .left)
            }
            // Positive Werte bewegen den Inhalt nach unten bzw. rechts: Er folgt dem Finger.
            guard let scroll = CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 2,
                                       wheel1: Int32(delta.dy.rounded()), wheel2: Int32(delta.dx.rounded()), wheel3: 0)
            else { return }
            scroll.location = point
            scroll.setIntegerValueField(.eventSourceUserData, value: Self.eventMarker)
            scroll.post(tap: .cghidEventTap)
        case .move(let point):
            if ownButtonHeld {
                post(.leftMouseDragged, at: point, button: .left, clickCount: 1)
            } else {
                post(.mouseMoved, at: point, button: .left)
            }
        case .warp(let point):
            CGWarpMouseCursorPosition(point)
            CGAssociateMouseAndMouseCursorPosition(1)
        }
    }

    /// Dash-Kachel angetippt; die App verbindet das mit der Auswahl der Kurzbefehle.
    var onDashTile: ((Int) -> Void)?

    func triggerDashTile(_ index: Int) {
        onDashTile?(index)
    }

    var onDashTileMoved: ((Int, Int) -> Void)?

    func moveDashTile(from: Int, to: Int) {
        onDashTileMoved?(from, to)
    }

    func perform(_ event: ControlEvent) {
        controlRunner.perform(event)
    }

    func perform(_ event: KeyEvent) {
        KeySender.post(event)
    }

    private func cgButton(_ button: MouseButton) -> CGMouseButton {
        button == .left ? .left : .right
    }

    private func post(_ type: CGEventType, at point: CGPoint, button: CGMouseButton, clickCount: Int? = nil) {
        guard let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: button)
        else { return }
        if let clickCount {
            event.setIntegerValueField(.mouseEventClickState, value: Int64(clickCount))
        }
        event.setIntegerValueField(.eventSourceUserData, value: Self.eventMarker)
        event.post(tap: .cghidEventTap)
    }
}
