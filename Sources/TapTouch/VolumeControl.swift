import AudioToolbox
import CoreAudio
import Foundation

/// Lautstärke und Stummschaltung des Standard-Ausgabegeräts: lesen, setzen, beobachten.
final class VolumeControl {
    /// Lautstärke, Stumm oder das Ausgabegerät hat sich geändert (auch von außen).
    var onChange: (() -> Void)?

    private var device = AudioDeviceID(kAudioObjectUnknown)
    private var volumeAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
        mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    private var muteAddress = AudioObjectPropertyAddress(
        mSelector: kAudioDevicePropertyMute,
        mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    private var defaultDeviceAddress = AudioObjectPropertyAddress(
        mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    private lazy var listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
        self?.onChange?()
    }

    init() {
        attachToDefaultDevice()
        // Kopfhörer eingesteckt, anderes Gerät gewählt: neu anhängen.
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &defaultDeviceAddress,
                                            DispatchQueue.main) { [weak self] _, _ in
            self?.attachToDefaultDevice()
            self?.onChange?()
        }
    }

    /// `nil`: Das Gerät hat keine Lautstärkeregelung (z. B. manche Monitore).
    var volume: Double? {
        guard device != kAudioObjectUnknown, AudioObjectHasProperty(device, &volumeAddress) else { return nil }
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(device, &volumeAddress, 0, nil, &size, &value) == noErr else { return nil }
        return Double(value)
    }

    var isMuted: Bool {
        guard device != kAudioObjectUnknown, AudioObjectHasProperty(device, &muteAddress) else { return false }
        var value = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(device, &muteAddress, 0, nil, &size, &value) == noErr else { return false }
        return value != 0
    }

    func setVolume(_ value: Double) {
        guard volume != nil else { return }
        var level = Float32(min(max(value, 0), 1))
        AudioObjectSetPropertyData(device, &volumeAddress, 0, nil, UInt32(MemoryLayout<Float32>.size), &level)
        // Wie bei den Lautstärketasten: Lauter stellen hebt die Stummschaltung auf.
        if level > 0, isMuted { setMuted(false) }
    }

    func toggleMute() {
        setMuted(!isMuted)
    }

    private func setMuted(_ muted: Bool) {
        guard device != kAudioObjectUnknown, AudioObjectHasProperty(device, &muteAddress) else { return }
        var value: UInt32 = muted ? 1 : 0
        AudioObjectSetPropertyData(device, &muteAddress, 0, nil, UInt32(MemoryLayout<UInt32>.size), &value)
    }

    private func attachToDefaultDevice() {
        if device != kAudioObjectUnknown {
            AudioObjectRemovePropertyListenerBlock(device, &volumeAddress, DispatchQueue.main, listener)
            AudioObjectRemovePropertyListenerBlock(device, &muteAddress, DispatchQueue.main, listener)
        }
        var newDevice = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &defaultDeviceAddress, 0, nil, &size, &newDevice)
        device = newDevice
        guard device != kAudioObjectUnknown else { return }
        AudioObjectAddPropertyListenerBlock(device, &volumeAddress, DispatchQueue.main, listener)
        AudioObjectAddPropertyListenerBlock(device, &muteAddress, DispatchQueue.main, listener)
    }
}
