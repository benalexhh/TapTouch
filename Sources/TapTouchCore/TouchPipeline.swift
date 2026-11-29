import CoreGraphics
import Foundation

/// Eine Eingabe in globalen Bildschirm-Koordinaten.
public enum PointerEvent: Equatable, Sendable {
    case buttonDown(MouseButton, at: CGPoint, clickCount: Int)
    case buttonUp(MouseButton, at: CGPoint, clickCount: Int)
    case drag(to: CGPoint)
    case scroll(delta: CGVector, at: CGPoint)
    /// Zeiger versetzen, ohne Klick.
    case warp(to: CGPoint)
    /// Zeiger bewegen; hält die App eine Taste, ist es ein Ziehen.
    case move(to: CGPoint)
}

/// Alles, was die Pipeline vom System braucht.
public protocol PointerEnvironment: AnyObject {
    /// `nil`: kein Tap-Bildschirm oder gespiegelt.
    var tapDisplayBounds: CGRect? { get }
    var isPhysicalButtonDown: Bool { get }
    var pointerLocation: CGPoint { get }
    func perform(_ event: PointerEvent)
}

/// Verbindet Finger-Daten mit dem System: Sperren, Abbildung auf den
/// Tap-Bildschirm, Zeiger-Rücksprung.
public final class TouchPipeline {
    public var isEnabled = true {
        didSet { if !isEnabled { cancel() } }
    }
    public var returnsPointer = true

    private let environment: PointerEnvironment
    private var recognizer: GestureRecognizer
    /// Für die laufende Berührung festgehalten.
    private var mapper: DisplayMapper?
    private var fingersDown = false
    /// Die laufende Berührung wird bis „alle Finger oben“ verworfen.
    private var ignoringTouch = false
    /// Wo der Zeiger stand, bevor die laufende Berührungsfolge begann.
    private var pointerBeforeSequence: CGPoint?
    /// Noch nicht gesendeter Bruchteil eines Punkts beim Scrollen.
    private var scrollRemainder = CGVector.zero

    public init(environment: PointerEnvironment, config: GestureConfig = GestureConfig()) {
        self.environment = environment
        self.recognizer = GestureRecognizer(config: config)
    }

    /// `true`, solange der Erkenner nicht in Ruhe ist.
    public var needsTicks: Bool { !recognizer.isIdle }

    public func handle(contacts: [TouchContact], time: TimeInterval) {
        let touchBegins = !contacts.isEmpty && !fingersDown
        fingersDown = !contacts.isEmpty

        if touchBegins {
            scrollRemainder = .zero
            if isEnabled, !environment.isPhysicalButtonDown, let bounds = environment.tapDisplayBounds {
                mapper = DisplayMapper(bounds: bounds)
                if recognizer.isIdle {
                    pointerBeforeSequence = environment.pointerLocation
                }
            } else {
                ignoringTouch = true
            }
        }
        if ignoringTouch {
            if contacts.isEmpty { ignoringTouch = false }
            perform(recognizer.tick(time: time))
            return
        }
        if fingersDown, environment.tapDisplayBounds != mapper?.bounds {
            cancel()
            return
        }
        perform(recognizer.update(contacts: contacts, time: time))
    }

    public func tick(time: TimeInterval) {
        perform(recognizer.tick(time: time))
    }

    /// Gerät weg, App endet, Bildschirm weg: gedrückte Taste loslassen.
    public func cancel() {
        perform(recognizer.cancel())
        pointerBeforeSequence = nil
        ignoringTouch = fingersDown
    }

    /// Das Tap wurde abgesteckt: Es kommt kein „alle Finger oben“ mehr.
    public func deviceDisconnected() {
        cancel()
        fingersDown = false
        ignoringTouch = false
    }

    private func perform(_ actions: [GestureAction]) {
        guard let mapper else { return }
        for action in actions {
            switch action {
            case .buttonDown(let button, let x, let y, let count):
                environment.perform(.buttonDown(button, at: mapper.point(x: x, y: y), clickCount: count))
            case .buttonUp(let button, let x, let y, let count):
                environment.perform(.buttonUp(button, at: mapper.point(x: x, y: y), clickCount: count))
            case .drag(let x, let y):
                environment.perform(.drag(to: mapper.point(x: x, y: y)))
            case .scroll(let dx, let dy, let x, let y):
                // Scroll-Events tragen ganze Punkte; der Rest wird für das nächste Paket aufgehoben,
                // sonst ginge langsames Scrollen verloren.
                let delta = mapper.delta(dx: dx, dy: dy)
                let total = CGVector(dx: scrollRemainder.dx + delta.dx, dy: scrollRemainder.dy + delta.dy)
                let whole = CGVector(dx: total.dx.rounded(.towardZero), dy: total.dy.rounded(.towardZero))
                scrollRemainder = CGVector(dx: total.dx - whole.dx, dy: total.dy - whole.dy)
                if whole != .zero {
                    environment.perform(.scroll(delta: whole, at: mapper.point(x: x, y: y)))
                }
            case .sequenceEnded:
                if returnsPointer, let home = pointerBeforeSequence, !mapper.bounds.contains(home) {
                    environment.perform(.warp(to: home))
                }
                pointerBeforeSequence = nil
            }
        }
    }
}
