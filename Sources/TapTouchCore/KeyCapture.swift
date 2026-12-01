import Foundation

/// Der Ablauf einer Tasten-Aufnahme: Der erste Tastendruck wird aufgenommen, und solange dieselbe
/// Taste danach gehalten bleibt, erreicht ihre Wiederholung das Fenster nicht. Sonst löste ein
/// etwas zu lang gehaltenes Return gleich den Knopf des Blatts aus.
public struct KeyCapture: Equatable, Sendable {
    public enum Verdict: Equatable, Sendable {
        /// Der Tastendruck gehört dem Fenster.
        case pass
        /// Der Tastendruck verschwindet.
        case swallow
        /// Der Tastendruck ist die Aufnahme (und verschwindet).
        case capture
    }

    private enum State: Equatable, Sendable {
        case idle, recording, draining
    }

    private var state = State.idle

    public init() {}

    /// Es wird auf einen Tastendruck gewartet.
    public var isRecording: Bool { state == .recording }
    /// Es wird aufgenommen oder die aufgenommene Taste ist noch gehalten.
    public var isActive: Bool { state != .idle }

    public mutating func start() { state = .recording }
    public mutating func stop() { state = .idle }

    public mutating func keyDown(isRepeat: Bool) -> Verdict {
        switch state {
        case .idle:
            return .pass
        case .recording:
            // Eine schon vorher gehaltene Taste wiederholt sich nur.
            guard !isRepeat else { return .swallow }
            state = .draining
            return .capture
        case .draining:
            guard !isRepeat else { return .swallow }
            state = .idle
            return .pass
        }
    }

    /// Eine Taste wurde losgelassen.
    public mutating func keyReleased() {
        if state == .draining { state = .idle }
    }
}
