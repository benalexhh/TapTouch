import Carbon
import Foundation
import TapTouchCore

/// Liest aus der aktiven Tastaturbelegung, welches Zeichen eine Taste erzeugt.
final class KeyLabelProvider {
    /// Die Belegung hat gewechselt.
    var onChange: (() -> Void)?

    private struct CacheKey: Hashable {
        let keyCode: UInt16
        let shift: Bool
        let option: Bool
        let capsLock: Bool
    }

    private var cache: [CacheKey: String] = [:]
    private var layoutData: Data?
    private var observer: NSObjectProtocol?

    init() {
        loadLayout()
        observer = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.Carbon.TISNotifySelectedKeyboardInputSourceChanged"),
            object: nil, queue: .main
        ) { [weak self] _ in
            self?.loadLayout()
            self?.onChange?()
        }
    }

    deinit {
        if let observer { DistributedNotificationCenter.default().removeObserver(observer) }
    }

    /// Zeichen der Taste mit diesen Sondertasten (nur ⇧, ⌥ und die Feststelltaste wirken); "" wenn keines.
    func label(keyCode: UInt16, modifiers: Set<KeyModifier>) -> String {
        let key = CacheKey(keyCode: keyCode, shift: modifiers.contains(.shift), option: modifiers.contains(.option),
                           capsLock: modifiers.contains(.capsLock))
        if let cached = cache[key] { return cached }
        let label = translate(key)
        cache[key] = label
        return label
    }

    private static let namedKeyCodes: [String: UInt16] = [
        "space": 49, "return": 36, "tab": 48, "esc": 53, "delete": 51,
        "up": 126, "down": 125, "left": 123, "right": 124,
        "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97,
        "f7": 98, "f8": 100, "f9": 101, "f10": 109, "f11": 103, "f12": 111,
    ]

    /// Tastencode für einen Namen (`space`, `up`, `f11`) oder für ein Zeichen in der aktiven
    /// Belegung: `z` meint die Taste, auf der in der aktiven Belegung ein z steht.
    func keyCode(for key: String) -> UInt16? {
        if let named = Self.namedKeyCodes[key] { return named }
        return (0...50).map(UInt16.init).first { label(keyCode: $0, modifiers: []).lowercased() == key }
    }

    private func loadLayout() {
        cache.removeAll()
        layoutData = nil
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return }
        layoutData = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
    }

    private func translate(_ key: CacheKey) -> String {
        guard let layoutData else { return "" }
        var carbonModifiers: UInt32 = 0
        if key.shift { carbonModifiers |= UInt32(shiftKey) }
        if key.option { carbonModifiers |= UInt32(optionKey) }
        if key.capsLock { carbonModifiers |= UInt32(alphaLock) }

        var deadKeyState: UInt32 = 0
        var characters = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = layoutData.withUnsafeBytes { raw -> OSStatus in
            UCKeyTranslate(raw.bindMemory(to: UCKeyboardLayout.self).baseAddress, key.keyCode,
                           UInt16(kUCKeyActionDisplay), carbonModifiers >> 8, UInt32(LMGetKbdType()),
                           OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeyState, characters.count,
                           &length, &characters)
        }
        guard status == noErr, length > 0 else { return "" }
        return String(utf16CodeUnits: characters, count: length)
    }
}
