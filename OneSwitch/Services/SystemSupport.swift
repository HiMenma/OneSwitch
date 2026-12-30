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
    @Published private(set) var statusText = ""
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
            statusText = L10n.t("launch.status.enabled")
        case .notRegistered:
            statusText = L10n.t("launch.status.notRegistered")
        case .requiresApproval:
            statusText = L10n.t("launch.status.requiresApproval")
        case .notFound:
            statusText = L10n.t("launch.status.notFound")
        @unknown default:
            statusText = L10n.t("launch.status.unknown")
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
            errorMessage = L10n.f("launch.error.update", error.localizedDescription)
        }
        refresh()
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

// MARK: - Permissions

enum PermissionStatusKind {
    case granted
    case denied
    case prompt
    case unknown
}

struct PermissionItem: Identifiable {
    let id: String
    let title: String
    let detail: String
    let status: String
    let statusKind: PermissionStatusKind
    let isGranted: Bool
    let url: URL
}

@MainActor
final class PermissionsCenter: ObservableObject {
    @Published private(set) var items: [PermissionItem] = []

    func refresh() {
        let accessibility = AXIsProcessTrusted()

        let bluetoothStatus: String
        let bluetoothKind: PermissionStatusKind
        let bluetoothGranted: Bool
        switch CBManager.authorization {
        case .allowedAlways:
            bluetoothStatus = L10n.t("permissions.status.allowed")
            bluetoothKind = .granted
            bluetoothGranted = true
        case .denied:
            bluetoothStatus = L10n.t("permissions.status.denied")
            bluetoothKind = .denied
            bluetoothGranted = false
        case .restricted:
            bluetoothStatus = L10n.t("permissions.status.restricted")
            bluetoothKind = .denied
            bluetoothGranted = false
        case .notDetermined:
            bluetoothStatus = L10n.t("permissions.status.firstUse")
            bluetoothKind = .prompt
            bluetoothGranted = false
        @unknown default:
            bluetoothStatus = L10n.t("permissions.status.unknown")
            bluetoothKind = .unknown
            bluetoothGranted = false
        }

        let automation = Self.automationStatus()

        items = [
            PermissionItem(
                id: "automation",
                title: L10n.t("permissions.automation.title"),
                detail: L10n.t("permissions.automation.detail"),
                status: automation.text,
                statusKind: automation.kind,
                isGranted: automation.granted,
                url: PermissionLinks.automation
            ),
            PermissionItem(
                id: "accessibility",
                title: L10n.t("permissions.accessibility.title"),
                detail: L10n.t("permissions.accessibility.detail"),
                status: accessibility ? L10n.t("permissions.status.allowed") : L10n.t("permissions.status.notAllowed"),
                statusKind: accessibility ? .granted : .denied,
                isGranted: accessibility,
                url: PermissionLinks.accessibility
            ),
            PermissionItem(
                id: "bluetooth",
                title: L10n.t("permissions.bluetooth.title"),
                detail: L10n.t("permissions.bluetooth.detail"),
                status: bluetoothStatus,
                statusKind: bluetoothKind,
                isGranted: bluetoothGranted,
                url: PermissionLinks.bluetooth
            )
        ]
    }

    private static func automationStatus() -> (text: String, kind: PermissionStatusKind, granted: Bool) {
        var target = AEAddressDesc()
        let bundleID = "com.apple.systemevents"
        let created = bundleID.withCString { pointer -> OSErr in
            AECreateDesc(typeApplicationBundleID, pointer, strlen(pointer), &target)
        }
        guard created == noErr else {
            return (L10n.t("permissions.status.unknown"), .unknown, false)
        }
        defer { AEDisposeDesc(&target) }

        let status = AEDeterminePermissionToAutomateTarget(&target, typeWildCard, typeWildCard, false)
        switch status {
        case noErr:
            return (L10n.t("permissions.status.allowed"), .granted, true)
        case OSStatus(errAEEventNotPermitted):
            return (L10n.t("permissions.status.denied"), .denied, false)
        case OSStatus(errAEEventWouldRequireUserConsent), OSStatus(procNotFound):
            return (L10n.t("permissions.status.firstUse"), .prompt, false)
        default:
            return (L10n.t("permissions.status.unknown"), .unknown, false)
        }
    }
}
