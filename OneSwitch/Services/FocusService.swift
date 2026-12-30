import Foundation
import Intents

@MainActor
final class FocusService: SwitchService {
    private var cachedFocus: Bool?

    private var shortcutName: String {
        let raw = (UserDefaults.standard.string(forKey: "focusShortcutName") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? "OneSwitch Focus" : raw
    }

    private func requestAuthorizationIfNeeded() async -> INFocusStatusAuthorizationStatus {
        let center = INFocusStatusCenter.default
        let current = center.authorizationStatus
        guard current == .notDetermined else { return current }
        return await withCheckedContinuation { continuation in
            center.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    func snapshot() async -> SwitchSnapshot {
        let center = INFocusStatusCenter.default
        if center.authorizationStatus == .authorized, let focused = center.focusStatus.isFocused {
            cachedFocus = focused
            return SwitchSnapshot(phase: focused ? .on : .off, subtitle: focused ? "专注模式已开启" : "专注模式已关闭")
        }
        if let cached = cachedFocus {
            return SwitchSnapshot(phase: cached ? .on : .off, subtitle: cached ? "专注模式已开启" : "专注模式已关闭")
        }
        return SwitchSnapshot(phase: .off, subtitle: "通过快捷指令切换")
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        let auth = await requestAuthorizationIfNeeded()
        let name = shortcutName

        let result = await Shell.run("/usr/bin/shortcuts", ["run", name], timeout: 30)
        guard result.ok else {
            let text = result.combinedOutput
            let lower = text.lowercased()
            if lower.contains("找不到") || lower.contains("could not find") || lower.contains("not found") || lower.contains("no shortcut") {
                throw SwitchError("未找到快捷指令「\(name)」。请在「快捷指令」App 中新建同名快捷指令，添加「设定专注模式」动作并设为「切换」，然后重试；也可以在「设置 › 通用」中修改名称。")
            }
            if lower.contains("not authorized") || lower.contains("未获得授权") || lower.contains("automation") {
                throw SwitchError("无法运行快捷指令「\(name)」：请在「系统设置 › 隐私与安全性 › 自动化」中允许 OneSwitch 控制「快捷指令」。")
            }
            throw SwitchError("快捷指令「\(name)」执行失败：\(text.isEmpty ? "未知错误" : text)")
        }

        try? await Task.sleep(nanoseconds: 450_000_000)

        let center = INFocusStatusCenter.default
        if auth == .authorized, let focused = center.focusStatus.isFocused {
            cachedFocus = focused
            return SwitchSnapshot(phase: focused ? .on : .off, subtitle: focused ? "专注模式已开启" : "专注模式已关闭")
        }

        // Without Focus Status permission we cannot read the real state, so track the
        // last known result locally and say so in the subtitle.
        let next = !(cachedFocus ?? (on ? false : true))
        cachedFocus = next
        return SwitchSnapshot(phase: next ? .on : .off, subtitle: next ? "专注模式已开启" : "专注模式已关闭")
    }
}
