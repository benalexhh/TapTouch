import AppKit
import CoreGraphics
import TapTouchCore

/// Hält den echten Mauszeiger vom Tap fern, solange dort die Oberfläche
/// liegt: Verirrt er sich mit Maus oder Trackpad dorthin, wird er dorthin
/// zurückgesetzt, wo er herkam. Liegt hinter dem Tap ein weiterer Bildschirm,
/// springt er stattdessen dorthin, damit er nicht gefangen ist.
final class PointerFence {
    private let tapBounds: () -> CGRect?
    private let screens: () -> [CGRect]
    private var monitor: Any?
    /// Letzte bekannte Position außerhalb des Tap.
    private var lastOutside: CGPoint?

    /// Aktiv, solange die Oberfläche sichtbar ist und nicht „Desktop“ gilt.
    var isActive = false {
        didSet {
            guard isActive != oldValue else { return }
            if isActive {
                monitor = NSEvent.addGlobalMonitorForEvents(
                    matching: [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
                ) { [weak self] _ in self?.pushOut() }
                pushOut()
            } else if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }
    }

    init(tapBounds: @escaping () -> CGRect?, screens: @escaping () -> [CGRect]) {
        self.tapBounds = tapBounds
        self.screens = screens
    }

    deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
    }

    private func pushOut() {
        let allowed = screens()
        guard let tap = tapBounds(), !allowed.isEmpty, let location = CGEvent(source: nil)?.location else { return }
        guard tap.contains(location) else {
            lastOutside = location
            return
        }
        let origin = lastOutside ?? location
        let target = PointerConfinement.passThrough(from: origin, across: tap, to: allowed)
            ?? PointerConfinement.move(from: origin, by: .zero, within: allowed)
        lastOutside = target
        CGWarpMouseCursorPosition(target)
        CGAssociateMouseAndMouseCursorPosition(1)
    }
}
