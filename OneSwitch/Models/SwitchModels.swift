import SwiftUI

// MARK: - Switch identity

enum SwitchID: String, CaseIterable, Codable, Identifiable, Hashable {
    case hideDesktopIcons
    case darkMode
    case keepAwake
    case screenSaver
    case airpods
    case focus
    case nightShift
    case trueTone
    case lowPowerMode
    case hideDock
    case hideWidgets
    case muteMicrophone
    case lockKeyboard
    case lockScreen
    case showHiddenFiles
    case cleanScreen
    case presentationMode
    case screenResolution

    var id: String { rawValue }
}

enum SwitchKind {
    case toggle
    case action
    case picker
}

struct SwitchDefinition: Identifiable {
    let id: SwitchID
    let title: String
    let symbol: String
    let kind: SwitchKind
    /// Some operations can surface a system permission or authorization dialog.
    let mayPrompt: Bool
    let initialSubtitle: String
    let detail: String
}

enum SwitchCatalog {
    static let defaultOrder: [SwitchID] = [
        .hideDesktopIcons, .darkMode, .keepAwake, .screenSaver, .airpods, .focus,
        .nightShift, .trueTone, .lowPowerMode, .hideDock, .hideWidgets, .muteMicrophone,
        .lockKeyboard, .lockScreen, .showHiddenFiles, .cleanScreen, .presentationMode, .screenResolution
    ]

    static let all: [SwitchDefinition] = [
        SwitchDefinition(
            id: .hideDesktopIcons, title: "隐藏桌面图标", symbol: "desktopcomputer", kind: .toggle, mayPrompt: false,
            initialSubtitle: "桌面图标可见",
            detail: "通过 Finder 偏好设置隐藏桌面上的文件与磁盘图标。切换时 Finder 会短暂刷新，未保存的 Finder 窗口可能关闭。"
        ),
        SwitchDefinition(
            id: .darkMode, title: "深色模式", symbol: "moon.fill", kind: .toggle, mayPrompt: true,
            initialSubtitle: "浅色外观",
            detail: "通过 System Events 切换系统外观。首次使用需要「自动化」权限，系统会弹出授权询问。"
        ),
        SwitchDefinition(
            id: .keepAwake, title: "保持唤醒", symbol: "cup.and.saucer.fill", kind: .toggle, mayPrompt: false,
            initialSubtitle: "按系统设置自动休眠",
            detail: "使用 IOPMAssertion 阻止空闲休眠与熄屏。退出 App 时自动释放，不会修改系统电源计划。"
        ),
        SwitchDefinition(
            id: .screenSaver, title: "屏幕保护", symbol: "play.rectangle.fill", kind: .action, mayPrompt: false,
            initialSubtitle: "轻点启动屏保",
            detail: "调用系统 ScreenSaverEngine 立即进入屏幕保护程序。"
        ),
        SwitchDefinition(
            id: .airpods, title: "连接 AirPods", symbol: "headphones", kind: .toggle, mayPrompt: true,
            initialSubtitle: "点按连接 AirPods",
            detail: "通过 IOBluetooth 连接已配对的 AirPods 或耳机，并把默认音频输出切换到该设备。首次使用需要「蓝牙」权限，可在「通用」中选择目标设备。"
        ),
        SwitchDefinition(
            id: .focus, title: "专注模式", symbol: "moon.zzz.fill", kind: .toggle, mayPrompt: true,
            initialSubtitle: "通过快捷指令切换",
            detail: "运行「快捷指令」App 中的指定快捷指令来切换专注模式。首次使用会请求读取专注状态，并在「快捷指令」中创建名为 OneSwitch Focus 的快捷指令（含「设定专注模式」切换动作）。"
        ),
        SwitchDefinition(
            id: .nightShift, title: "夜览", symbol: "sunset.fill", kind: .toggle, mayPrompt: false,
            initialSubtitle: "夜览已关闭",
            detail: "通过 CoreBrightness 私有接口控制 Night Shift。属于私有 API，macOS 系统更新后可能失效；不可用时开关会自动禁用并提示。"
        ),
        SwitchDefinition(
            id: .trueTone, title: "原彩显示", symbol: "sun.max.fill", kind: .toggle, mayPrompt: false,
            initialSubtitle: "原彩显示已关闭",
            detail: "通过 CoreBrightness 私有接口控制 True Tone。仅支持的显示器可用，外接显示器或不支持的 Mac 会自动禁用。"
        ),
        SwitchDefinition(
            id: .lowPowerMode, title: "低电量模式", symbol: "battery.50percent", kind: .toggle, mayPrompt: true,
            initialSubtitle: "低电量模式已关闭",
            detail: "调用 pmset 切换低电量模式。写入需要管理员权限，每次切换系统都会弹出密码对话框；不支持低电量模式的 Mac 会自动禁用。"
        ),
        SwitchDefinition(
            id: .hideDock, title: "自动隐藏 Dock", symbol: "dock.rectangle", kind: .toggle, mayPrompt: false,
            initialSubtitle: "Dock 始终显示",
            detail: "修改 Dock 的自动隐藏设置。切换时 Dock 会短暂重启，属于正常现象。"
        ),
        SwitchDefinition(
            id: .hideWidgets, title: "隐藏小组件", symbol: "square.grid.2x2.fill", kind: .toggle, mayPrompt: false,
            initialSubtitle: "桌面小组件可见",
            detail: "隐藏桌面上的小组件。切换时窗口管理器会短暂刷新。"
        ),
        SwitchDefinition(
            id: .muteMicrophone, title: "静音麦克风", symbol: "mic.slash.fill", kind: .toggle, mayPrompt: false,
            initialSubtitle: "输入未静音",
            detail: "将当前默认音频输入设备静音。设备不支持静音属性时改为把输入音量归零，并记住恢复前的音量。"
        ),
        SwitchDefinition(
            id: .lockKeyboard, title: "锁定键盘", symbol: "keyboard.fill", kind: .toggle, mayPrompt: true,
            initialSubtitle: "键盘正常输入",
            detail: "通过 CGEventTap 拦截键盘事件，鼠标仍可使用。需要「辅助功能」权限；锁定后点击屏幕右上角的悬浮提示即可解锁。"
        ),
        SwitchDefinition(
            id: .lockScreen, title: "锁定屏幕", symbol: "lock.fill", kind: .action, mayPrompt: false,
            initialSubtitle: "轻点锁定屏幕",
            detail: "调用系统锁屏接口立即锁定屏幕。"
        ),
        SwitchDefinition(
            id: .showHiddenFiles, title: "显示隐藏文件", symbol: "eye.fill", kind: .toggle, mayPrompt: false,
            initialSubtitle: "不显示隐藏文件",
            detail: "切换 Finder 的 AppleShowAllFiles 设置并重启 Finder，让隐藏文件显示出来。"
        ),
        SwitchDefinition(
            id: .cleanScreen, title: "清屏", symbol: "sparkles", kind: .action, mayPrompt: false,
            initialSubtitle: "轻点覆盖所有屏幕",
            detail: "用纯黑窗口覆盖所有显示器，方便清洁屏幕或专注。点击任意位置或按 Esc 退出，切换应用时也会自动退出。"
        ),
        SwitchDefinition(
            id: .presentationMode, title: "演示模式", symbol: "rectangle.on.rectangle.fill", kind: .toggle, mayPrompt: false,
            initialSubtitle: "隐藏桌面并保持唤醒",
            detail: "组合开关：隐藏桌面图标与桌面小组件，并保持屏幕唤醒。关闭时恢复开启前的状态。"
        ),
        SwitchDefinition(
            id: .screenResolution, title: "屏幕分辨率", symbol: "arrow.up.left.and.arrow.down.right", kind: .picker, mayPrompt: false,
            initialSubtitle: "读取当前分辨率",
            detail: "使用 CoreGraphics 公共接口切换主显示器分辨率。部分显示器或虚拟显示器只提供一种可用分辨率。"
        )
    ]

    private static let byID: [SwitchID: SwitchDefinition] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    static func definition(for id: SwitchID) -> SwitchDefinition {
        byID[id] ?? all[0]
    }
}

// MARK: - Runtime state

struct SwitchSnapshot: Equatable {
    enum Phase: Equatable {
        case on
        case off
    }

    var phase: Phase = .off
    var subtitle: String
    var isBusy: Bool = false
    var isUnavailable: Bool = false
    /// Momentary actions (screen saver, lock screen) briefly show a success state.
    var transientSuccess: Bool = false

    var isOn: Bool { phase == .on }

    static func unavailable(_ subtitle: String) -> SwitchSnapshot {
        SwitchSnapshot(phase: .off, subtitle: subtitle, isUnavailable: true)
    }
}

struct SwitchError: LocalizedError {
    let message: String
    let permissionURL: URL?

    init(_ message: String, permissionURL: URL? = nil) {
        self.message = message
        self.permissionURL = permissionURL
    }

    var errorDescription: String? { message }
}

enum PermissionLinks {
    static let automation = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!
    static let accessibility = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
    static let bluetooth = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth")!
    static let loginItems = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!
}
