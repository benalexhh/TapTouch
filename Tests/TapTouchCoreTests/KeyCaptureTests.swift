import Testing
@testable import TapTouchCore

@Suite struct KeyCaptureTests {
    @Test func withoutARecordingEveryKeyPasses() {
        var capture = KeyCapture()
        let verdict = capture.keyDown(isRepeat: false)
        #expect(verdict == .pass)
        #expect(!capture.isActive)
    }

    @Test func theFirstKeyPressIsCaptured() {
        var capture = KeyCapture()
        capture.start()
        #expect(capture.isRecording)
        let verdict = capture.keyDown(isRepeat: false)
        #expect(verdict == .capture)
        #expect(!capture.isRecording)
    }

    @Test func aKeyHeldSinceBeforeTheRecordingIsSwallowedAndDoesNotEndIt() {
        var capture = KeyCapture()
        capture.start()
        let verdict = capture.keyDown(isRepeat: true)
        #expect(verdict == .swallow)
        #expect(capture.isRecording)
    }

    @Test func theCapturedKeyHeldDownDoesNotReachTheWindow() {
        var capture = KeyCapture()
        capture.start()
        _ = capture.keyDown(isRepeat: false)
        let first = capture.keyDown(isRepeat: true)
        let second = capture.keyDown(isRepeat: true)
        #expect(first == .swallow)
        #expect(second == .swallow)
        #expect(capture.isActive)
    }

    @Test func releasingTheKeyEndsTheSwallowing() {
        var capture = KeyCapture()
        capture.start()
        _ = capture.keyDown(isRepeat: false)
        capture.keyReleased()
        #expect(!capture.isActive)
        let next = capture.keyDown(isRepeat: false)
        #expect(next == .pass)
    }

    @Test func aFreshKeyPressAfterTheCaptureGoesToTheWindow() {
        var capture = KeyCapture()
        capture.start()
        _ = capture.keyDown(isRepeat: false)
        let next = capture.keyDown(isRepeat: false)
        #expect(next == .pass)
        #expect(!capture.isActive)
    }

    @Test func releasingAKeyWhileRecordingKeepsRecording() {
        var capture = KeyCapture()
        capture.start()
        capture.keyReleased()
        #expect(capture.isRecording)
    }

    @Test func stoppingEndsEverything() {
        var capture = KeyCapture()
        capture.start()
        capture.stop()
        #expect(!capture.isActive)
        let verdict = capture.keyDown(isRepeat: false)
        #expect(verdict == .pass)
    }
}
