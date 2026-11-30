import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import TapTouchCore

@Suite struct SiteIconImageTests {
    /// Ein einfarbiges Bild in diesem Format.
    func image(width: Int, height: Int, type: String = "public.png") -> Data {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, type as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, context.makeImage()!, nil)
        #expect(CGImageDestinationFinalize(destination))
        return data as Data
    }

    func size(ofPNG data: Data?) -> (Int, Int)? {
        guard let data, let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetType(source) as String? == "public.png",
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return (image.width, image.height)
    }

    @Test func largePNGIsShrunkTo128() {
        let result = size(ofPNG: SiteIconImage.png(from: image(width: 512, height: 512)))
        #expect(result?.0 == 128 && result?.1 == 128)
    }

    @Test func smallIconKeepsItsSize() {
        let result = size(ofPNG: SiteIconImage.png(from: image(width: 32, height: 32)))
        #expect(result?.0 == 32 && result?.1 == 32)
    }

    @Test func proportionsAreKept() {
        let result = size(ofPNG: SiteIconImage.png(from: image(width: 400, height: 200)))
        #expect(result?.0 == 128 && result?.1 == 64)
    }

    @Test func jpegIsAccepted() {
        #expect(size(ofPNG: SiteIconImage.png(from: image(width: 64, height: 64, type: "public.jpeg"))) != nil)
    }

    @Test func hugeCanvasIsRejectedBeforeDecoding() {
        #expect(SiteIconImage.png(from: image(width: 5000, height: 8)) == nil)
        #expect(SiteIconImage.png(from: image(width: 8, height: 5000)) == nil)
    }

    @Test func documentsAndVectorsAreNotImages() {
        let svg = Data("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"16\" height=\"16\"><rect width=\"16\" height=\"16\"/></svg>".utf8)
        #expect(SiteIconImage.png(from: svg) == nil)
        let pdf = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 16, height: 16)
        let context = CGContext(consumer: CGDataConsumer(data: pdf)!, mediaBox: &box, nil)!
        context.beginPDFPage(nil)
        context.fill(box)
        context.endPDFPage()
        context.closePDF()
        #expect(pdf.length > 0)
        #expect(SiteIconImage.png(from: pdf as Data) == nil)
        #expect(SiteIconImage.png(from: image(width: 16, height: 16, type: "public.tiff")) == nil)
    }

    @Test func nonsenseIsNoImage() {
        #expect(SiteIconImage.png(from: Data()) == nil)
        #expect(SiteIconImage.png(from: Data("<html><body>404</body></html>".utf8)) == nil)
        #expect(SiteIconImage.png(from: Data(repeating: 0x89, count: 4096)) == nil)
    }
}
