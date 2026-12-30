import Foundation
import AppKit
import ServiceManagement
import ApplicationServices
import CoreBluetooth
import Carbon

// MARK: - Launch at login

@MainActor
final class LaunchAtLoginController: ObservableObject {
    @Published private(set) var isEnabled = false
    @Published private(set) var statusText = "未设置开机自启"
    @Published private(set) var requiresApproval = false
    @Published var errorMessage: String?

    init() {
        refresh()
    }

    func refresh() {
        let status = SMAppService.mainApp.status
        isEnabled = status == .enabled
        requiresApproval = status == .requiresApproval
        switch status {
        case .enabled:
            statusText = "登录时自动打开 OneSwitch"
        case .notRegistered:
            statusText = "登录时不会自动打开"
        case .requiresApproval:
            statusText = "需要在系统设置的登录项中允许"
        case .notFound:
            statusText = "系统未找到登录项，请先把 App 移到「应用程序」文件夹"
        @unknown default:
            statusText = "未知状态"
        }
    }

    func setEnabled(_ on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            errorMessage = nil
        } catch {
            errorMessage = "无法更新开机自启：\(error.localizedDescription)"
        }
        refresh()
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

// MARK: - Permissions

struct PermissionItem: Identifiable {
    let id: String
    let title: String
    let detail: String
    let status: String
    let isGranted: Bool
    let url: URL
}

@MainActor
final class PermissionsCenter: ObservableObject {
    @Published private(set) var items: [PermissionItem] = []

    func refresh() {
        let accessibility = AXIsProcessTrusted()

        let bluetoothStatus: String
        let bluetoothGranted: Bool
        switch CBManager.authorization {
        case .allowedAlways:
            bluetoothStatus = "已允许"
            bluetoothGranted = true
        case .denied:
            bluetoothStatus = "已拒绝"
            bluetoothGranted = false
        case .restricted:
            bluetoothStatus = "受限制"
            bluetoothGranted = false
        case .notDetermined:
            bluetoothStatus = "首次使用时询问"
            bluetoothGranted = false
        @unknown default:
            bluetoothStatus = "未知"
            bluetoothGranted = false
        }

        let automation = Self.automationStatus()

        items = [
            PermissionItem(
                id: "automation",
                title: "自动化",
                detail: "切换深色模式时控制 System Events",
                status: automation.text,
                isGranted: automation.granted,
                url: PermissionLinks.automation
            ),
            PermissionItem(
                id: "accessibility",
                title: "辅助功能",
                detail: "锁定键盘时拦截按键事件",
                status: accessibility ? "已允许" : "未允许",
                isGranted: accessibility,
                url: PermissionLinks.accessibility
            ),
            PermissionItem(
                id: "bluetooth",
                title: "蓝牙",
                detail: "查找并连接已配对的 AirPods 或耳机",
                status: bluetoothStatus,
                isGranted: bluetoothGranted,
                url: PermissionLinks.bluetooth
            )
        ]
    }

    private static func automationStatus() -> (text: String, granted: Bool) {
        var target = AEAddressDesc()
        let bundleID = "com.apple.systemevents"
        let created = bundleID.withCString { pointer -> OSErr in
            AECreateDesc(typeApplicationBundleID, pointer, strlen(pointer), &target)
        }
        guard created == noErr else { return ("未知", false) }
        defer { AEDisposeDesc(&target) }

        let status = AEDeterminePermissionToAutomateTarget(&target, typeWildCard, typeWildCard, false)
        switch status {
        case noErr:
            return ("已允许", true)
        case OSStatus(errAEEventNotPermitted):
            return ("已拒绝", false)
        case OSStatus(errAEEventWouldRequireUserConsent), OSStatus(procNotFound):
            return ("首次使用时询问", false)
        default:
            return ("未知", false)
        }
    }
}
