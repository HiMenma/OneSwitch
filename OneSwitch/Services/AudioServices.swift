import Foundation
import CoreAudio

// MARK: - CoreAudio helpers

enum AudioHardware {
    static let systemObject = AudioObjectID(kAudioObjectSystemObject)

    static func address(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope,
        element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    }

    static func allDeviceIDs() -> [AudioDeviceID] {
        var addr = address(kAudioHardwarePropertyDevices, scope: kAudioObjectPropertyScopeGlobal)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(systemObject, &addr, 0, nil, &size) == noErr, size > 0 else { return [] }
        let count = Int(size) / MemoryLayout<AudioDeviceID>.size
        var ids = [AudioDeviceID](repeating: 0, count: count)
        var outSize = size
        guard AudioObjectGetPropertyData(systemObject, &addr, 0, nil, &outSize, &ids) == noErr else { return [] }
        return ids
    }

    static func defaultInputDevice() -> AudioDeviceID? {
        var addr = address(kAudioHardwarePropertyDefaultInputDevice, scope: kAudioObjectPropertyScopeGlobal)
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(systemObject, &addr, 0, nil, &size, &device)
        guard status == noErr, device != 0 else { return nil }
        return device
    }

    static func hasStreams(_ device: AudioDeviceID, scope: AudioObjectPropertyScope) -> Bool {
        var addr = address(kAudioDevicePropertyStreams, scope: scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device, &addr, 0, nil, &size) == noErr else { return false }
        return size > 0
    }

    static func deviceName(_ device: AudioDeviceID) -> String? {
        var addr = address(kAudioObjectPropertyName, scope: kAudioObjectPropertyScopeGlobal)
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &name)
        guard status == noErr, let name else { return nil }
        return name.takeRetainedValue() as String
    }

    static func isSettable(_ device: AudioDeviceID, _ addr: inout AudioObjectPropertyAddress) -> Bool {
        var settable: DarwinBoolean = false
        let status = AudioObjectIsPropertySettable(device, &addr, &settable)
        return status == noErr && settable.boolValue
    }

    static func getUInt32(_ device: AudioDeviceID, _ addr: inout AudioObjectPropertyAddress) -> UInt32? {
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &value)
        return status == noErr ? value : nil
    }

    static func setUInt32(_ device: AudioDeviceID, _ addr: inout AudioObjectPropertyAddress, _ value: UInt32) -> Bool {
        var copy = value
        let size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectSetPropertyData(device, &addr, 0, nil, size, &copy) == noErr
    }

    static func getFloat32(_ device: AudioDeviceID, _ addr: inout AudioObjectPropertyAddress) -> Float32? {
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &value)
        return status == noErr ? value : nil
    }

    static func setFloat32(_ device: AudioDeviceID, _ addr: inout AudioObjectPropertyAddress, _ value: Float32) -> Bool {
        var copy = value
        let size = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectSetPropertyData(device, &addr, 0, nil, size, &copy) == noErr
    }

    static func setDefaultOutput(matchingName name: String) -> Bool {
        let outputs = allDeviceIDs().filter { hasStreams($0, scope: kAudioObjectPropertyScopeOutput) }
        let named = outputs.compactMap { id -> (AudioDeviceID, String)? in
            guard let deviceName = deviceName(id), !deviceName.isEmpty else { return nil }
            return (id, deviceName)
        }
        let target = named.first { $0.1.localizedCaseInsensitiveCompare(name) == .orderedSame }
            ?? named.first { $0.1.localizedCaseInsensitiveContains(name) || name.localizedCaseInsensitiveContains($0.1) }
        guard let target else { return false }
        var addr = address(kAudioHardwarePropertyDefaultOutputDevice, scope: kAudioObjectPropertyScopeGlobal)
        var device = target.0
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        return AudioObjectSetPropertyData(systemObject, &addr, 0, nil, size, &device) == noErr
    }
}

// MARK: - Microphone mute

@MainActor
final class MicrophoneService: SwitchService {
    private var savedVolume: Float32?

    private func muteAddress() -> AudioObjectPropertyAddress {
        AudioHardware.address(kAudioDevicePropertyMute, scope: kAudioObjectPropertyScopeInput)
    }

    private func volumeAddress(element: AudioObjectPropertyElement) -> AudioObjectPropertyAddress {
        AudioHardware.address(kAudioDevicePropertyVolumeScalar, scope: kAudioObjectPropertyScopeInput, element: element)
    }

    private func readVolumeLocked(_ device: AudioDeviceID) -> (element: AudioObjectPropertyElement, value: Float32)? {
        for element in [kAudioObjectPropertyElementMain, AudioObjectPropertyElement(1), AudioObjectPropertyElement(2)] {
            var addr = volumeAddress(element: element)
            if let value = AudioHardware.getFloat32(device, &addr) {
                return (element, value)
            }
        }
        return nil
    }

    private func settableVolumeElementLocked(_ device: AudioDeviceID) -> AudioObjectPropertyElement? {
        for element in [kAudioObjectPropertyElementMain, AudioObjectPropertyElement(1), AudioObjectPropertyElement(2)] {
            var addr = volumeAddress(element: element)
            guard AudioHardware.getFloat32(device, &addr) != nil else { continue }
            if AudioHardware.isSettable(device, &addr) { return element }
        }
        return nil
    }

    private func muteSettableLocked(_ device: AudioDeviceID) -> Bool {
        var addr = muteAddress()
        guard AudioHardware.getUInt32(device, &addr) != nil else { return false }
        return AudioHardware.isSettable(device, &addr)
    }

    private func isMutedLocked(_ device: AudioDeviceID) -> Bool {
        var addr = muteAddress()
        if let mute = AudioHardware.getUInt32(device, &addr), mute == 1 { return true }
        if let volume = readVolumeLocked(device), volume.value <= 0.0001 { return true }
        return false
    }

    func snapshot() async -> SwitchSnapshot {
        guard let device = AudioHardware.defaultInputDevice() else {
            return .unavailable(L10n.t("mic.unavailable.noInput"))
        }
        let muted = isMutedLocked(device)
        return SwitchSnapshot(
            phase: muted ? .on : .off,
            subtitle: L10n.t(muted ? "mic.subtitle.on" : "mic.subtitle.off")
        )
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        guard let device = AudioHardware.defaultInputDevice() else {
            throw SwitchError(L10n.t("mic.error.noDevice"))
        }

        let canMute = muteSettableLocked(device)
        let volumeElement = settableVolumeElementLocked(device)

        if on {
            if isMutedLocked(device) { return snapshotLocked(device) }
            savedVolume = readVolumeLocked(device)?.value
            if canMute {
                var addr = muteAddress()
                guard AudioHardware.setUInt32(device, &addr, 1) else {
                    throw SwitchError(L10n.t("mic.error.muteFailed"))
                }
            } else if let volumeElement {
                var addr = volumeAddress(element: volumeElement)
                guard AudioHardware.setFloat32(device, &addr, 0) else {
                    throw SwitchError(L10n.t("mic.error.volumeZeroFailed"))
                }
            } else {
                throw SwitchError(L10n.t("mic.error.unsupported"))
            }
        } else {
            if canMute {
                var addr = muteAddress()
                _ = AudioHardware.setUInt32(device, &addr, 0)
            }
            if let volumeElement {
                var addr = volumeAddress(element: volumeElement)
                let current = AudioHardware.getFloat32(device, &addr) ?? 1
                if current <= 0.0001 {
                    let restore = (savedVolume ?? 0) > 0.01 ? savedVolume! : 0.5
                    guard AudioHardware.setFloat32(device, &addr, restore) else {
                        throw SwitchError(L10n.t("mic.error.restoreFailed"))
                    }
                }
            }
            savedVolume = nil
        }

        let muted = isMutedLocked(device)
        if muted != on {
            throw SwitchError(L10n.t("mic.error.unchanged"))
        }
        return snapshotLocked(device)
    }

    private func snapshotLocked(_ device: AudioDeviceID) -> SwitchSnapshot {
        let muted = isMutedLocked(device)
        return SwitchSnapshot(
            phase: muted ? .on : .off,
            subtitle: L10n.t(muted ? "mic.subtitle.on" : "mic.subtitle.off")
        )
    }
}
