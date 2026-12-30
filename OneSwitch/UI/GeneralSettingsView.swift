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
            (address: device.address, label: device.isConnected ? "\(device.name) · 已连接" : device.name)
        }
        let selected = model.airpodsAddress
        if !selected.isEmpty && !options.contains(where: { $0.address == selected }) {
            options.append((address: selected, label: "已保存的设备"))
        }
        return options
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 30) {
            SettingsSection(title: "启动") {
                VStack(alignment: .leading, spacing: 12) {
                    ToggleSettingRow(
                        title: "登录时自动打开",
                        detail: launch.statusText,
                        isOn: launch.isEnabled,
                        theme: theme,
                        action: { launch.setEnabled(!launch.isEnabled) }
                    )
                    if launch.requiresApproval {
                        FlatGlassButton(title: "打开登录项设置", systemImage: "gearshape.fill") {
                            launch.openSystemSettings()
                        }
                    }
                    if let error = launch.errorMessage {
                        Text(error)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(theme.danger)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text("开机自启使用 SMAppService 注册当前 App。把 OneSwitch 放进「应用程序」文件夹后再开启，成功率最高。")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            SettingsSection(
                title: "耳机设备",
                caption: "自动模式会优先选择已连接的 AirPods，其次是已配对的 AirPods 或耳机。指定设备后，「连接 AirPods」只操作这一台。"
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    SettingsRow(
                        title: "默认连接设备",
                        detail: manager.pairedAudioDevices.isEmpty ? "尚未读取设备列表，点右侧刷新。首次刷新会请求蓝牙权限。" : "已发现 \(manager.pairedAudioDevices.count) 个已配对的音频设备。"
                    ) {
                        Picker("", selection: $model.airpodsAddress) {
                            Text("自动选择（优先 AirPods）").tag("")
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
                        FlatGlassButton(title: "刷新设备", systemImage: "arrow.clockwise") {
                            manager.reloadPairedDevices()
                        }
                        if !manager.pairedAudioDevices.isEmpty {
                            Text("连接后会尝试把系统音频输出切到该设备")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(theme.textSecondary)
                        }
                    }
                }
            }

            SettingsSection(
                title: "专注模式",
                caption: "macOS 没有公开的专注模式写入接口。这里通过「快捷指令」App 运行一个切换专注模式的快捷指令，并在授权后读取专注状态。"
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    SettingsRow(
                        title: "快捷指令名称",
                        detail: "在「快捷指令」中新建同名快捷指令，添加「设定专注模式」动作，并设为「切换」。留空时使用 OneSwitch Focus。"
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
                title: "系统权限",
                caption: "权限只在对应开关首次使用时请求。若曾拒绝，可在这里打开对应的系统设置页面；部分权限修改后需要重新打开 OneSwitch。"
            ) {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(spacing: 10) {
                        ForEach(permissions.items) { item in
                            PermissionRow(item: item, theme: theme)
                        }
                    }
                    FlatGlassButton(title: "重新检查", systemImage: "arrow.clockwise") {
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
        .accessibilityValue(isOn ? "已开启" : "已关闭")
    }
}

private struct PermissionRow: View {
    let item: PermissionItem
    let theme: Theme

    private var statusColor: Color {
        if item.isGranted { return theme.success }
        if item.status.contains("拒绝") || item.status.contains("未允许") || item.status.contains("受限制") {
            return theme.danger
        }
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
            FlatGlassButton(title: "打开设置", systemImage: "arrow.up.right") {
                NSWorkspace.shared.open(item.url)
            }
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 44)
    }
}
