import Testing
@testable import TapTouchCore

/// Baut ein 64-Byte-Paket mit Report-ID 4, wie es das Tap sendet.
func report(_ fingers: [(id: Int, touching: Bool, x: UInt16, y: UInt16)]) -> [UInt8] {
    var r = [UInt8](repeating: 0, count: 64)
    r[0] = 4
    for (i, f) in fingers.enumerated() {
        let o = 1 + i * 5
        r[o] = UInt8(f.id & 0x3F) | (f.touching ? 0x40 : 0)
        r[o + 1] = UInt8(f.x & 0xFF); r[o + 2] = UInt8(f.x >> 8)
        r[o + 3] = UInt8(f.y & 0xFF); r[o + 4] = UInt8(f.y >> 8)
    }
    r[55] = UInt8(fingers.filter(\.touching).count)
    return r
}

@Suite struct TouchReportParserTests {
    @Test func noFingers() { #expect(TouchReportParser.parse(report([])) == []) }
    @Test func oneFingerCenter() {
        #expect(TouchReportParser.parse(report([(3, true, 8192, 4800)])) == [TouchContact(id: 3, x: 0.5, y: 0.5)])
    }
    @Test func liftedFingerIsDropped() {
        #expect(TouchReportParser.parse(report([(0, false, 100, 100), (1, true, 16384, 9600)])) == [TouchContact(id: 1, x: 1, y: 1)])
    }
    @Test func tenFingers() {
        #expect(TouchReportParser.parse(report((0..<10).map { ($0, true, 0, 0) }))?.count == 10)
    }
    @Test func outOfRangeIsClamped() {
        #expect(TouchReportParser.parse(report([(0, true, 65535, 65535)])) == [TouchContact(id: 0, x: 1, y: 1)])
    }
    @Test func wrongReportID() { var r = report([]); r[0] = 3; #expect(TouchReportParser.parse(r) == nil) }
    @Test func tooShort() { #expect(TouchReportParser.parse(Array(report([]).prefix(55))) == nil) }
    @Test func empty() { #expect(TouchReportParser.parse([]) == nil) }
}
