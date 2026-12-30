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
        let name = (device.name ?? device.nameOrAddress ?? "耳机").trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "耳机" : name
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
            return .unavailable("需要蓝牙权限")
        }
        // Do not call IOBluetooth before the user has granted Bluetooth access:
        // querying paired devices would trigger the system prompt on first refresh.
        if CBManager.authorization == .notDetermined {
            return SwitchSnapshot(phase: .off, subtitle: "点按连接 AirPods")
        }
        guard let device = targetDevice() else {
            return SwitchSnapshot(phase: .off, subtitle: "未发现已配对的耳机")
        }
        if device.isConnected() {
            return SwitchSnapshot(phase: .on, subtitle: "已连接 · 点按断开")
        }
        return SwitchSnapshot(phase: .off, subtitle: "已配对 · 点按连接")
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        if permissionDenied() {
            throw SwitchError(
                "需要蓝牙权限：请在「系统设置 › 隐私与安全性 › 蓝牙」中允许 OneSwitch，然后重试。",
                permissionURL: PermissionLinks.bluetooth
            )
        }

        guard let device = targetDevice() else {
            if permissionDenied() {
                throw SwitchError(
                    "需要蓝牙权限：请在「系统设置 › 隐私与安全性 › 蓝牙」中允许 OneSwitch，然后重试。",
                    permissionURL: PermissionLinks.bluetooth
                )
            }
            if CBManager.authorization == .notDetermined {
                throw SwitchError(
                    "尚未获得蓝牙权限，或没有找到已配对的耳机。请允许 OneSwitch 使用蓝牙，并先在「系统设置 › 蓝牙」中配对 AirPods 或耳机。",
                    permissionURL: PermissionLinks.bluetooth
                )
            }
            throw SwitchError("没有找到已配对的耳机。请先在「系统设置 › 蓝牙」中配对 AirPods 或耳机。")
        }

        let name = Self.displayName(device)

        if on {
            if device.isConnected() { return snapshotLocked(device, name: name) }
            let result = device.openConnection()
            guard result == kIOReturnSuccess else {
                let reason = result == kIOReturnNotResponding ? "设备无响应" : "IOBluetooth 错误 \(result)"
                throw SwitchError("无法连接 \(name)（\(reason)）。请确认耳机已开机、在附近，并已在系统设置中配对。")
            }
            for _ in 0..<28 {
                if device.isConnected() { break }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            guard device.isConnected() else {
                throw SwitchError("连接 \(name) 超时。请确认耳机已开机，或在「系统设置 › 蓝牙」中手动连接。")
            }
            // Route system audio to the newly connected device when possible.
            _ = AudioHardware.setDefaultOutput(matchingName: name)
            return snapshotLocked(device, name: name)
        } else {
            guard device.isConnected() else { return snapshotLocked(device, name: name) }
            let result = device.closeConnection()
            guard result == kIOReturnSuccess else {
                throw SwitchError("无法断开 \(name)（IOBluetooth 错误 \(result)）。")
            }
            for _ in 0..<12 {
                if !device.isConnected() { break }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            guard !device.isConnected() else {
                throw SwitchError("无法断开 \(name)，可能仍有音频正在使用该设备。")
            }
            return snapshotLocked(device, name: name)
        }
    }

    private func snapshotLocked(_ device: IOBluetoothDevice, name: String) -> SwitchSnapshot {
        if device.isConnected() {
            return SwitchSnapshot(phase: .on, subtitle: "已连接 · 点按断开")
        }
        return SwitchSnapshot(phase: .off, subtitle: "已配对 · 点按连接")
    }
}
