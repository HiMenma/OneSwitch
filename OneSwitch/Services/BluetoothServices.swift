import Foundation
import IOBluetooth
import CoreBluetooth

struct BluetoothDeviceInfo: Identifiable, Hashable {
    let address: String
    let name: String
    let isConnected: Bool
    let isAirPodsLike: Bool

    var id: String { address }
}

final class AirPodsService: SwitchService {
    private static func isAudioDevice(_ device: IOBluetoothDevice) -> Bool {
        device.deviceClassMajor == UInt32(kBluetoothDeviceClassMajorAudio) || isAirPodsLike(name: device.name ?? "")
    }

    private static func isAirPodsLike(name: String) -> Bool {
        let lower = name.lowercased()
        let keywords = ["airpods", "beats", "headphone", "earbud", "buds", "耳机", "耳塞", "头戴"]
        return keywords.contains { lower.contains($0) }
    }

    private static func displayName(_ device: IOBluetoothDevice) -> String {
        let fallback = L10n.t("airpods.defaultName")
        let name = (device.name ?? device.nameOrAddress ?? fallback).trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? fallback : name
    }

    /// Lists paired audio devices. Calling this may trigger the Bluetooth permission prompt.
    static func listPairedAudioDevices() -> [BluetoothDeviceInfo] {
        guard let devices = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else { return [] }
        var result: [BluetoothDeviceInfo] = []
        for device in devices {
            guard let address = device.addressString, isAudioDevice(device) else { continue }
            let name = displayName(device)
            result.append(
                BluetoothDeviceInfo(
                    address: address,
                    name: name,
                    isConnected: device.isConnected(),
                    isAirPodsLike: isAirPodsLike(name: name)
                )
            )
        }
        return result.sorted { lhs, rhs in
            if lhs.isConnected != rhs.isConnected { return lhs.isConnected }
            if lhs.isAirPodsLike != rhs.isAirPodsLike { return lhs.isAirPodsLike }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    private func targetDevice() -> IOBluetoothDevice? {
        guard let devices = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else { return nil }
        let audioDevices = devices.filter { Self.isAudioDevice($0) }
        let configured = UserDefaults.standard.string(forKey: "airpodsAddress") ?? ""
        if !configured.isEmpty,
           let match = audioDevices.first(where: { $0.addressString == configured }) {
            return match
        }
        if let connectedAirPods = audioDevices.first(where: { $0.isConnected() && Self.isAirPodsLike(name: $0.name ?? "") }) {
            return connectedAirPods
        }
        if let airPods = audioDevices.first(where: { Self.isAirPodsLike(name: $0.name ?? "") }) {
            return airPods
        }
        return audioDevices.first
    }

    private func permissionDenied() -> Bool {
        let auth = CBManager.authorization
        return auth == .denied || auth == .restricted
    }

    func snapshot() async -> SwitchSnapshot {
        if permissionDenied() {
            return .unavailable(L10n.t("airpods.unavailable.permission"))
        }
        // Do not call IOBluetooth before the user has granted Bluetooth access:
        // querying paired devices would trigger the system prompt on first refresh.
        if CBManager.authorization == .notDetermined {
            return SwitchSnapshot(phase: .off, subtitle: L10n.t("airpods.subtitle.connect"))
        }
        guard let device = targetDevice() else {
            return SwitchSnapshot(phase: .off, subtitle: L10n.t("airpods.subtitle.noPaired"))
        }
        if device.isConnected() {
            return SwitchSnapshot(phase: .on, subtitle: L10n.t("airpods.subtitle.connected"))
        }
        return SwitchSnapshot(phase: .off, subtitle: L10n.t("airpods.subtitle.paired"))
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        if permissionDenied() {
            throw SwitchError(
                L10n.t("airpods.error.permission"),
                permissionURL: PermissionLinks.bluetooth
            )
        }

        guard let device = targetDevice() else {
            if permissionDenied() {
                throw SwitchError(
                    L10n.t("airpods.error.permission"),
                    permissionURL: PermissionLinks.bluetooth
                )
            }
            if CBManager.authorization == .notDetermined {
                throw SwitchError(
                    L10n.t("airpods.error.notDetermined"),
                    permissionURL: PermissionLinks.bluetooth
                )
            }
            throw SwitchError(L10n.t("airpods.error.noPaired"))
        }

        let name = Self.displayName(device)

        if on {
            if device.isConnected() { return snapshotLocked(device, name: name) }
            let result = device.openConnection()
            guard result == kIOReturnSuccess else {
                let reason = result == kIOReturnNotResponding
                    ? L10n.t("airpods.error.notResponding")
                    : L10n.f("airpods.error.ioBluetooth", Int(result))
                throw SwitchError(L10n.f("airpods.error.connectFailed", name, reason))
            }
            for _ in 0..<28 {
                if device.isConnected() { break }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            guard device.isConnected() else {
                throw SwitchError(L10n.f("airpods.error.connectTimeout", name))
            }
            // Route system audio to the newly connected device when possible.
            _ = AudioHardware.setDefaultOutput(matchingName: name)
            return snapshotLocked(device, name: name)
        } else {
            guard device.isConnected() else { return snapshotLocked(device, name: name) }
            let result = device.closeConnection()
            guard result == kIOReturnSuccess else {
                throw SwitchError(L10n.f("airpods.error.disconnectFailed", name, Int(result)))
            }
            for _ in 0..<12 {
                if !device.isConnected() { break }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            guard !device.isConnected() else {
                throw SwitchError(L10n.f("airpods.error.disconnectBusy", name))
            }
            return snapshotLocked(device, name: name)
        }
    }

    private func snapshotLocked(_ device: IOBluetoothDevice, name: String) -> SwitchSnapshot {
        if device.isConnected() {
            return SwitchSnapshot(phase: .on, subtitle: L10n.t("airpods.subtitle.connected"))
        }
        return SwitchSnapshot(phase: .off, subtitle: L10n.t("airpods.subtitle.paired"))
    }
}
