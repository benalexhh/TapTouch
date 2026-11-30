import AppKit
import TapTouchCore

/// Holt die Symbole von Webseiten für die Abzeichen der Kürzel-Kacheln und legt sie ab.
///
/// Abgerufen werden nur die Seiten, die in der Einstellungsdatei unter „seite“ stehen, nur über
/// https und ohne Cookies. Ein abgelegtes Symbol wird nie von selbst neu geholt.
///
/// Der Zustand wird nur auf dem Main-Thread angefasst; der Abruf selbst läuft ohne ihn.
final class SiteIconStore: @unchecked Sendable {
    /// Ein Symbol ist angekommen. Auf dem Main-Thread.
    var onChange: (() -> Void)?

    private let folder: URL
    private var images: [String: NSImage] = [:]
    private var loading: Set<String> = []
    private var failed: Set<String> = []
    private let session: URLSession
    private let redirects = HTTPSOnlyRedirects()

    private static let maxBytes = 1024 * 1024
    /// Kantenlänge der Ablage in Pixeln; reichlich für das kleine Abzeichen.
    private static let storedSize = 128

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        folder = support.appendingPathComponent("TapTouch/Seiten-Symbole", isDirectory: true)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 30
        configuration.httpAdditionalHeaders = ["User-Agent": "TapTouch"]
        session = URLSession(configuration: configuration, delegate: redirects, delegateQueue: nil)
    }

    /// Das Symbol der Seite, falls es schon da ist.
    func image(for host: String) -> NSImage? {
        if let image = images[host] { return image }
        let file = folder.appendingPathComponent(SiteIcon.fileName(for: host))
        guard let image = NSImage(contentsOf: file), image.isValid else { return nil }
        images[host] = image
        return image
    }

    /// Holt die Symbole, die noch fehlen. Je Seite läuft höchstens ein Abruf.
    func request(_ hosts: Set<String>) {
        for host in hosts where image(for: host) == nil && !loading.contains(host) && !failed.contains(host) {
            loading.insert(host)
            let session = session
            Task.detached { [weak self] in
                let data = await Self.fetch(host, session: session)
                DispatchQueue.main.async { self?.finish(host, pngData: data) }
            }
        }
    }

    /// Gescheiterte Seiten dürfen es noch einmal versuchen (nach geänderter Einstellungsdatei).
    func retryFailed() {
        failed.removeAll()
    }

    private func finish(_ host: String, pngData: Data?) {
        loading.remove(host)
        guard let pngData, let image = NSImage(data: pngData) else {
            failed.insert(host)
            return
        }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try pngData.write(to: folder.appendingPathComponent(SiteIcon.fileName(for: host)), options: .atomic)
        } catch {
            // Ohne Ablage gilt das Symbol nur bis zum nächsten Start.
        }
        images[host] = image
        onChange?()
    }

    // MARK: Abruf (nicht auf dem Main-Thread)

    /// Das Symbol als PNG, oder `nil`.
    private static func fetch(_ host: String, session: URLSession) async -> Data? {
        var candidates: [URL] = []
        if let homepage = SiteIcon.homepage(of: host), let (data, final) = await load(homepage, session: session) {
            candidates = SiteIcon.candidates(inHTML: String(decoding: data, as: UTF8.self), base: final)
        }
        if let fallback = SiteIcon.fallback(for: host) { candidates.append(fallback) }
        // Nicht jede Seite hinter jedem genannten Symbol abklappern.
        for url in candidates.prefix(4) {
            if let (data, _) = await load(url, session: session), let png = png(from: data) { return png }
        }
        return nil
    }

    /// Lädt höchstens `maxBytes`; `nil` bei Fehler, Fehlerstatus oder zu großer Antwort.
    /// Liefert auch die Adresse nach Weiterleitungen, damit relative Angaben stimmen.
    private static func load(_ url: URL, session: URLSession) async -> (Data, URL)? {
        guard url.scheme?.lowercased() == "https" else { return nil }
        do {
            let (bytes, response) = try await session.bytes(from: url)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let final = http.url, final.scheme?.lowercased() == "https",
                  response.expectedContentLength <= Int64(maxBytes) else { return nil }
            var data = Data()
            for try await byte in bytes {
                data.append(byte)
                if data.count > maxBytes { return nil }
            }
            return (data, final)
        } catch {
            return nil
        }
    }

    /// Liest die Daten als Bild und zeichnet es verkleinert als PNG. `nil`, wenn es kein Bild ist.
    private static func png(from data: Data) -> Data? {
        guard !data.isEmpty, let image = NSImage(data: data), image.isValid,
              image.size.width > 0, image.size.height > 0 else { return nil }
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: storedSize, pixelsHigh: storedSize,
                                            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return nil }
        bitmap.size = NSSize(width: storedSize, height: storedSize)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        image.draw(in: NSRect(x: 0, y: 0, width: storedSize, height: storedSize), from: .zero,
                   operation: .copy, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.representation(using: .png, properties: [:])
    }
}

/// Folgt Weiterleitungen nur, solange sie bei https bleiben.
private final class HTTPSOnlyRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(request.url?.scheme?.lowercased() == "https" ? request : nil)
    }
}
