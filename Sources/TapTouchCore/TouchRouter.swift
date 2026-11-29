/// Ein Finger, der auf Leiste oder Zurück-Knopf aufgesetzt hat.
public struct ChromeTouch: Equatable, Sendable {
    public let contact: TouchContact
    /// `.tab(_)` oder `.backButton`: wo der Finger aufgesetzt hat.
    public let origin: SurfaceRegion

    public init(contact: TouchContact, origin: SurfaceRegion) {
        self.contact = contact
        self.origin = origin
    }
}

public struct RoutedTouches: Equatable, Sendable {
    /// Auf `.content` aufgesetzt.
    public var content: [TouchContact]
    /// Auf Leiste oder Zurück-Knopf aufgesetzt.
    public var chrome: [ChromeTouch]
    /// Außerhalb der Oberfläche aufgesetzt (nur in `.screen`).
    public var outside: [TouchContact]

    public init(content: [TouchContact] = [], chrome: [ChromeTouch] = [], outside: [TouchContact] = []) {
        self.content = content
        self.chrome = chrome
        self.outside = outside
    }
}

/// Ordnet jeden Finger der Fläche zu, auf der er aufgesetzt hat. Er bleibt
/// ihr bis zum Abheben zugeordnet, egal wohin er wandert.
public struct TouchRouter {
    private enum Owner {
        case region(SurfaceRegion)
        case outside
        case discarded
    }

    private var owners: [Int: Owner] = [:]

    public init() {}

    public mutating func route(_ contacts: [TouchContact], layout: SurfaceLayout) -> RoutedTouches {
        // Eine ID, die in diesem Paket fehlt, gilt als abgehoben.
        let present = Set(contacts.map(\.id))
        owners = owners.filter { present.contains($0.key) }

        var routed = RoutedTouches()
        for contact in contacts {
            let owner: Owner
            if let known = owners[contact.id] {
                owner = known
            } else {
                owner = layout.region(atX: contact.x, y: contact.y).map(Owner.region) ?? .outside
                owners[contact.id] = owner
            }
            switch owner {
            case .region(.content): routed.content.append(contact)
            case .region(let region): routed.chrome.append(ChromeTouch(contact: contact, origin: region))
            case .outside: routed.outside.append(contact)
            case .discarded: break
            }
        }
        return routed
    }

    /// Alle aufliegenden Finger gelten ab jetzt als verworfen, bis sie abheben (Ansichtswechsel).
    public mutating func discardCurrentTouches() {
        for id in owners.keys { owners[id] = .discarded }
    }

    /// Diese Finger tun nichts mehr, bis sie abheben.
    public mutating func discard(ids: Set<Int>) {
        for id in ids where owners[id] != nil { owners[id] = .discarded }
    }

    /// Gerät weg.
    public mutating func reset() {
        owners.removeAll()
    }
}

/// Erkennt einen Tipp auf Leiste oder Zurück-Knopf: aufsetzen und auf
/// derselben Fläche abheben.
public struct ChromeTapDetector {
    private var trackedID: Int?
    private var origin: SurfaceRegion?
    /// Nach dem Abheben des verfolgten Fingers: warten, bis alle weg sind.
    private var waitingForAllLifted = false

    /// Zum Hervorheben.
    public private(set) var pressed: SurfaceRegion?

    public init() {}

    public mutating func update(_ touches: [ChromeTouch], layout: SurfaceLayout) -> SurfaceRegion? {
        if touches.isEmpty { waitingForAllLifted = false }

        if let id = trackedID {
            if let touch = touches.first(where: { $0.contact.id == id }) {
                let inside = layout.region(atX: touch.contact.x, y: touch.contact.y) == origin
                pressed = inside ? origin : nil
                return nil
            }
            // Der verfolgte Finger hat abgehoben.
            let tapped = pressed
            trackedID = nil
            origin = nil
            pressed = nil
            waitingForAllLifted = !touches.isEmpty
            return tapped
        }

        if !waitingForAllLifted, let first = touches.first {
            trackedID = first.contact.id
            origin = first.origin
            pressed = first.origin
        }
        return nil
    }

    public mutating func reset() {
        self = ChromeTapDetector()
    }
}
