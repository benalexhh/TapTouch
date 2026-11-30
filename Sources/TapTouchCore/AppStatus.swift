public enum TapDisplayAvailability: Sendable {
    case notFound, mirrored, found
}

/// Was die Statuszeile im Menü zeigt. Es gilt der erste zutreffende Grund.
public enum AppStatus: Equatable, Sendable {
    case inputMonitoringMissing
    case tapDisconnected
    case displayNotFound
    case displayMirrored
    case accessibilityMissing
    case disabled
    case active

    public static func resolve(inputMonitoringDenied: Bool, tapConnected: Bool, display: TapDisplayAvailability,
                               accessibilityTrusted: Bool, enabled: Bool) -> AppStatus {
        if inputMonitoringDenied { return .inputMonitoringMissing }
        if !tapConnected { return .tapDisconnected }
        switch display {
        case .notFound: return .displayNotFound
        case .mirrored: return .displayMirrored
        case .found: break
        }
        if !accessibilityTrusted { return .accessibilityMissing }
        return enabled ? .active : .disabled
    }
}
