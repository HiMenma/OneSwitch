import Foundation
import IOKit.pwr_mgt
import Darwin

// MARK: - Dark Mode

final class DarkModeService: SwitchService {
    func snapshot() async -> SwitchSnapshot {
        let result = Shell.runSync("/usr/bin/defaults", ["read", "-g", "AppleInterfaceStyle"])
        let dark = result.ok && result.stdout.trimmingCharacters(in: .whitespacesAndNewlines).caseInsensitiveCompare("Dark") == .orderedSame
        return SwitchSnapshot(phase: dark ? .on : .off, subtitle: dark ? "深色外观" : "浅色外观")
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        let script = """
        tell application "System Events"
            tell appearance preferences
                set dark mode to \(on ? "true" : "false")
            end tell
        end tell
        """
        let result = await Shell.run("/usr/bin/osascript", ["-e", script], timeout: 15)
        guard result.ok else {
            throw SwitchError(
                AppleScriptErrorMapper.message(for: result, fallback: "无法切换外观"),
                permissionURL: PermissionLinks.automation
            )
        }
        try? await Task.sleep(nanoseconds: 180_000_000)
        let snap = await snapshot()
        if snap.isOn != on {
            throw SwitchError("系统外观没有改变，请检查「系统设置 › 外观」或稍后重试。")
        }
        return snap
    }
}

// MARK: - Keep Awake

@MainActor
final class KeepAwakeService: SwitchService {
    private var assertionIDs: [IOPMAssertionID] = []
    private var active = false

    func snapshot() async -> SwitchSnapshot {
        SwitchSnapshot(phase: active ? .on : .off, subtitle: active ? "屏幕与系统保持唤醒" : "按系统设置自动休眠")
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        if on {
            guard !active else { return SwitchSnapshot(phase: .on, subtitle: "屏幕与系统保持唤醒") }
            let reason = "OneSwitch 正在保持唤醒" as CFString
            let types = [
                kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString
            ]
            var created: [IOPMAssertionID] = []
            for type in types {
                var id: IOPMAssertionID = 0
                let result = IOPMAssertionCreateWithName(type, IOPMAssertionLevel(kIOPMAssertionLevelOn), reason, &id)
                if result == kIOReturnSuccess {
                    created.append(id)
                }
            }
            guard created.count == types.count else {
                for id in created { IOPMAssertionRelease(id) }
                throw SwitchError("无法创建电源断言（IOPMAssertion 返回错误），请稍后重试。")
            }
            assertionIDs = created
            active = true
            return SwitchSnapshot(phase: .on, subtitle: "屏幕与系统保持唤醒")
        } else {
            releaseLocked()
            return SwitchSnapshot(phase: .off, subtitle: "按系统设置自动休眠")
        }
    }

    func release() {
        releaseLocked()
    }

    private func releaseLocked() {
        for id in assertionIDs {
            IOPMAssertionRelease(id)
        }
        assertionIDs.removeAll()
        active = false
    }
}

// MARK: - Screen Saver

final class ScreenSaverService: SwitchService {
    private let enginePath = "/System/Library/CoreServices/ScreenSaverEngine.app"

    func snapshot() async -> SwitchSnapshot {
        if !FileManager.default.fileExists(atPath: enginePath) {
            return .unavailable("未找到系统屏保程序")
        }
        return SwitchSnapshot(phase: .off, subtitle: "轻点启动屏保")
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        guard FileManager.default.fileExists(atPath: enginePath) else {
            throw SwitchError("当前系统未找到 ScreenSaverEngine。")
        }
        let result = await Shell.run("/usr/bin/open", ["-a", enginePath], timeout: 8)
        guard result.ok else {
            throw SwitchError("无法启动屏幕保护程序：\(result.combinedOutput)")
        }
        return SwitchSnapshot(phase: .off, subtitle: "轻点启动屏保", transientSuccess: true)
    }
}

// MARK: - Low Power Mode

final class LowPowerModeService: SwitchService {
    private func readState() -> (supported: Bool, on: Bool) {
        let result = Shell.runSync("/usr/bin/pmset", ["-g"])
        guard result.ok else { return (false, false) }
        for line in result.stdout.split(separator: "\n") {
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            if parts.first == "lowpowermode" {
                let value = parts.last.map(String.init) ?? "0"
                return (true, value == "1")
            }
        }
        return (false, false)
    }

    func snapshot() async -> SwitchSnapshot {
        let state = readState()
        guard state.supported else { return .unavailable("此 Mac 不支持低电量模式") }
        return SwitchSnapshot(phase: state.on ? .on : .off, subtitle: state.on ? "低电量模式已开启" : "低电量模式已关闭")
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        guard readState().supported else {
            throw SwitchError("此 Mac 不支持低电量模式。")
        }
        let value = on ? 1 : 0
        let script = "do shell script \"/usr/bin/pmset -a lowpowermode \(value)\" with administrator privileges"
        let result = await Shell.run("/usr/bin/osascript", ["-e", script], timeout: 120)
        guard result.ok else {
            let text = result.combinedOutput
            let lower = text.lowercased()
            if lower.contains("-128") || lower.contains("cancel") || lower.contains("取消") {
                throw SwitchError("已取消。切换低电量模式需要输入管理员密码。")
            }
            if lower.contains("not supported") || lower.contains("不支持") || lower.contains("unsupported") {
                throw SwitchError("当前 Mac 或电源状态不支持低电量模式。")
            }
            throw SwitchError("切换低电量模式失败：\(text.isEmpty ? "pmset 返回错误" : text)")
        }
        try? await Task.sleep(nanoseconds: 500_000_000)
        let snap = await snapshot()
        if snap.isOn != on {
            throw SwitchError("低电量模式状态没有改变，可能被电源策略限制。")
        }
        return snap
    }
}

// MARK: - Lock Screen

final class LockScreenService: SwitchService {
    private let loginFrameworkPath = "/System/Library/PrivateFrameworks/login.framework/login"

    func snapshot() async -> SwitchSnapshot {
        SwitchSnapshot(phase: .off, subtitle: "轻点锁定屏幕")
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        if let handle = dlopen(loginFrameworkPath, RTLD_NOW) {
            if let symbol = dlsym(handle, "SACLockScreenImmediate") {
                typealias LockFunction = @convention(c) () -> Int32
                let lock = unsafeBitCast(symbol, to: LockFunction.self)
                let result = lock()
                if result == 0 {
                    return SwitchSnapshot(phase: .off, subtitle: "轻点锁定屏幕", transientSuccess: true)
                }
            }
        }

        // Fallback: Control-Command-Q via System Events (needs Accessibility).
        let script = "tell application \"System Events\" to keystroke \"q\" using {control down, command down}"
        let result = await Shell.run("/usr/bin/osascript", ["-e", script], timeout: 12)
        guard result.ok else {
            throw SwitchError(
                AppleScriptErrorMapper.message(for: result, fallback: "无法锁定屏幕", permissionLink: PermissionLinks.accessibility),
                permissionURL: PermissionLinks.accessibility
            )
        }
        return SwitchSnapshot(phase: .off, subtitle: "轻点锁定屏幕", transientSuccess: true)
    }
}

// MARK: - Presentation Mode (composite)

@MainActor
final class PresentationService: SwitchService {
    private enum Keys {
        static let active = "oneswitch.presentation.active"
        static let savedIconsHidden = "oneswitch.presentation.savedIconsHidden"
        static let savedWidgetsHidden = "oneswitch.presentation.savedWidgetsHidden"
        static let savedKeepAwake = "oneswitch.presentation.savedKeepAwake"
    }

    private let desktopIcons: DefaultsToggleService
    private let widgets: DefaultsToggleService
    private let keepAwake: KeepAwakeService
    private var active: Bool

    init(desktopIcons: DefaultsToggleService, widgets: DefaultsToggleService, keepAwake: KeepAwakeService) {
        self.desktopIcons = desktopIcons
        self.widgets = widgets
        self.keepAwake = keepAwake
        active = UserDefaults.standard.bool(forKey: Keys.active)
    }

    func snapshot() async -> SwitchSnapshot {
        SwitchSnapshot(phase: active ? .on : .off, subtitle: active ? "演示中 · 桌面已隐藏" : "隐藏桌面并保持唤醒")
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        if on { try await activate() } else { try await deactivate() }
        return await snapshot()
    }

    private func activate() async throws {
        let iconsHidden = await desktopIcons.snapshot().isOn
        let widgetsHidden = await widgets.snapshot().isOn
        let awake = await keepAwake.snapshot().isOn

        let defaults = UserDefaults.standard
        defaults.set(iconsHidden, forKey: Keys.savedIconsHidden)
        defaults.set(widgetsHidden, forKey: Keys.savedWidgetsHidden)
        defaults.set(awake, forKey: Keys.savedKeepAwake)

        do {
            if !iconsHidden { _ = try await desktopIcons.set(true) }
            if !widgetsHidden { _ = try await widgets.set(true) }
            if !awake { _ = try await keepAwake.set(true) }
        } catch {
            // Restore every component to its pre-activation state. Re-applying the
            // saved value is harmless when that component was not changed yet.
            _ = try? await keepAwake.set(awake)
            _ = try? await widgets.set(widgetsHidden)
            _ = try? await desktopIcons.set(iconsHidden)
            throw SwitchError("启动演示模式失败：\((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)")
        }

        active = true
        defaults.set(true, forKey: Keys.active)
    }

    private func deactivate() async throws {
        let defaults = UserDefaults.standard
        let savedIconsHidden = defaults.bool(forKey: Keys.savedIconsHidden)
        let savedWidgetsHidden = defaults.bool(forKey: Keys.savedWidgetsHidden)
        let savedAwake = defaults.bool(forKey: Keys.savedKeepAwake)

        var failures: [String] = []
        do {
            if !savedIconsHidden { _ = try await desktopIcons.set(false) }
        } catch { failures.append(error.localizedDescription) }
        do {
            if !savedWidgetsHidden { _ = try await widgets.set(false) }
        } catch { failures.append(error.localizedDescription) }
        do {
            if !savedAwake { _ = try await keepAwake.set(false) }
        } catch { failures.append(error.localizedDescription) }

        if !failures.isEmpty {
            throw SwitchError("退出演示模式时部分设置未恢复：\(failures.joined(separator: "；"))")
        }

        active = false
        defaults.set(false, forKey: Keys.active)
    }
}
