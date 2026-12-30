import SwiftUI
import CoreBluetooth
import AppKit

struct GeneralSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var manager: SwitchManager
    @StateObject private var launch = LaunchAtLoginController()
    @StateObject private var permissions = PermissionsCenter()

    private var theme: Theme { Theme(appearance: model.appearance) }

    private var bluetoothDeviceOptions: [(address: String, label: String)] {
        var options = manager.pairedAudioDevices.map { device in
            (address: device.address, label: device.isConnected ? L10n.f("general.audio.connectedSuffix", device.name) : device.name)
        }
        let selected = model.airpodsAddress
        if !selected.isEmpty && !options.contains(where: { $0.address == selected }) {
            options.append((address: selected, label: L10n.t("general.audio.savedDevice")))
        }
        return options
    }

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { model.language },
            set: { model.setLanguage($0) }
        )
    }

    private var pairedDevicesDetail: String {
        let count = manager.pairedAudioDevices.count
        if count == 0 {
            return L10n.t("general.audio.devicesEmpty")
        }
        if count == 1 {
            return L10n.t("general.audio.devicesFound.one")
        }
        return L10n.f("general.audio.devicesFound.other", count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 30) {
            SettingsSection(title: L10n.t("general.section.language")) {
                SettingsRow(
                    title: L10n.t("general.language.title"),
                    detail: L10n.t("general.language.detail")
                ) {
                    Picker("", selection: languageBinding) {
                        ForEach(AppLanguage.allCases) { language in
                            Text(language.title).tag(language)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 218)
                    .tint(theme.textPrimary)
                }
            }

            SettingsSection(title: L10n.t("general.section.launch")) {
                VStack(alignment: .leading, spacing: 12) {
                    ToggleSettingRow(
                        title: L10n.t("general.launch.title"),
                        detail: launch.statusText,
                        isOn: launch.isEnabled,
                        theme: theme,
                        action: { launch.setEnabled(!launch.isEnabled) }
                    )
                    if launch.requiresApproval {
                        FlatGlassButton(title: L10n.t("general.launch.openSettings"), systemImage: "gearshape.fill") {
                            launch.openSystemSettings()
                        }
                    }
                    if let error = launch.errorMessage {
                        Text(error)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(theme.danger)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(L10n.t("general.launch.caption"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            SettingsSection(
                title: L10n.t("general.section.audio"),
                caption: L10n.t("general.audio.caption")
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    SettingsRow(
                        title: L10n.t("general.audio.title"),
                        detail: pairedDevicesDetail
                    ) {
                        Picker("", selection: $model.airpodsAddress) {
                            Text(L10n.t("general.audio.auto")).tag("")
                            ForEach(bluetoothDeviceOptions, id: \.address) { option in
                                Text(option.label).tag(option.address)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .frame(width: 218)
                        .tint(theme.textPrimary)
                    }

                    HStack(spacing: 10) {
                        FlatGlassButton(title: L10n.t("general.audio.refresh"), systemImage: "arrow.clockwise") {
                            manager.reloadPairedDevices()
                        }
                        if !manager.pairedAudioDevices.isEmpty {
                            Text(L10n.t("general.audio.note"))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(theme.textSecondary)
                        }
                    }
                }
            }

            SettingsSection(
                title: L10n.t("general.section.focus"),
                caption: L10n.t("general.focus.caption")
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    SettingsRow(
                        title: L10n.t("general.focus.title"),
                        detail: L10n.t("general.focus.detail")
                    ) {
                        TextField("OneSwitch Focus", text: $model.focusShortcutName)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(theme.textPrimary)
                            .padding(.horizontal, 12)
                            .frame(width: 218, height: 32)
                            .background {
                                Squircle(radius: 16).fill(theme.fieldBackground)
                            }
                            .onSubmit {
                                let trimmed = model.focusShortcutName.trimmingCharacters(in: .whitespacesAndNewlines)
                                model.focusShortcutName = trimmed.isEmpty ? "OneSwitch Focus" : trimmed
                            }
                    }
                }
            }

            SettingsSection(
                title: L10n.t("general.section.permissions"),
                caption: L10n.t("general.permissions.caption")
            ) {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(spacing: 10) {
                        ForEach(permissions.items) { item in
                            PermissionRow(item: item, theme: theme)
                        }
                    }
                    FlatGlassButton(title: L10n.t("general.permissions.recheck"), systemImage: "arrow.clockwise") {
                        permissions.refresh()
                    }
                }
            }
        }
        .onAppear {
            launch.refresh()
            permissions.refresh()
            if CBManager.authorization == .allowedAlways {
                manager.reloadPairedDevices()
            }
        }
        .onChange(of: model.language) { _, _ in
            launch.refresh()
            permissions.refresh()
        }
    }
}

private struct ToggleSettingRow: View {
    let title: String
    let detail: String
    let isOn: Bool
    let theme: Theme
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Text(detail)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                GlassToggle(isOn: isOn, isBusy: false, isEnabled: true, theme: theme)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background {
                Squircle(radius: 14).fill(theme.hover.opacity(hovering ? 1 : 0))
            }
            .contentShape(Squircle(radius: 14))
        }
        .buttonStyle(PressScaleStyle(scale: 0.99))
        .onHover { value in
            withAnimation(.easeOut(duration: 0.14)) { hovering = value }
        }
        .accessibilityLabel(title)
        .accessibilityValue(L10n.t(isOn ? "common.on" : "common.off"))
    }
}

private struct PermissionRow: View {
    let item: PermissionItem
    let theme: Theme

    private var statusColor: Color {
        if item.isGranted { return theme.success }
        if item.statusKind == .denied { return theme.danger }
        return theme.accent
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text(item.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    HStack(spacing: 4) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 5, height: 5)
                        Text(item.status)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(statusColor)
                    }
                }
                Text(item.detail)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(theme.textSecondary)
            }
            Spacer(minLength: 12)
            FlatGlassButton(title: L10n.t("common.openSettings"), systemImage: "arrow.up.right") {
                NSWorkspace.shared.open(item.url)
            }
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 44)
    }
}
