import CoreGraphics
import Foundation
import ImageIO

/// Macht aus den Daten, die eine Webseite als Symbol liefert, ein kleines PNG.
///
/// Die Daten kommen aus dem Netz. Deshalb werden nur wenige Rasterformate angenommen (keine
/// Dokumente oder Vektorbilder wie PDF und SVG), und die Größe wird geprüft, bevor ein Pixel
/// entpackt wird.
public enum SiteIconImage {
    private static let acceptedTypes: Set<String> = [
        "public.png", "com.microsoft.ico", "public.jpeg", "com.compuserve.gif", "org.webmproject.webp",
    ]
    /// Größere Bilder werden nicht entpackt.
    private static let maxSourcePixels = 4096

    /// `nil`, wenn die Daten kein angenommenes Bild sind. Das Ergebnis ist höchstens `maxPixel`
    /// breit und hoch; die Proportionen bleiben.
    public static func png(from data: Data, maxPixel: Int = 128) -> Data? {
        guard !data.isEmpty, let source = CGImageSourceCreateWithData(data as CFData, nil),
              let type = CGImageSourceGetType(source) as String?, acceptedTypes.contains(type) else { return nil }
        // Eine .ico-Datei enthält mehrere Größen: die größte nehmen, die noch zulässig ist.
        var best: (index: Int, pixels: Int)?
        for index in 0..<min(CGImageSourceGetCount(source), 32) {
            guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
                  let width = properties[kCGImagePropertyPixelWidth] as? Int,
                  let height = properties[kCGImagePropertyPixelHeight] as? Int,
                  width > 0, height > 0, width <= maxSourcePixels, height <= maxSourcePixels else { continue }
            if best == nil || max(width, height) > best!.pixels { best = (index, max(width, height)) }
        }
        guard let best else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: min(maxPixel, best.pixels),
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, best.index, options as CFDictionary) else {
            return nil
        }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }
}
