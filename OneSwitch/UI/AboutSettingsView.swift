import SwiftUI
import AppKit

struct AboutSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var manager: SwitchManager

    private var theme: Theme { Theme(appearance: model.appearance) }

    private var version: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "版本 \(short)（\(build)）"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack(alignment: .center, spacing: 18) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 82, height: 82)
                VStack(alignment: .leading, spacing: 5) {
                    Text("OneSwitch")
                        .font(.system(size: 26, weight: .bold))
                        .tracking(-0.4)
                        .foregroundStyle(theme.textPrimary)
                    Text("菜单栏开关集 · \(version)")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(theme.textSecondary)
                }
            }

            Text("一个用 SwiftUI 与 AppKit 从零实现的 macOS 菜单栏开关集。图标、玻璃面板、交互与文案均为原创，不包含 Fireball Studio 的商标、素材或代码。")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(theme.textSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            SettingsSection(title: "设计") {
                Text("界面是一块玻璃板，信息压在玻璃下，可交互控件浮在玻璃上。同一层级的信息压扁在一个平面里，用留白而不是卡片、描边和分割线组织层级；面板采用连续圆角超椭圆（squircle）与同心圆角，玻璃外只有悬浮控件使用 .glassEffect(.clear.interactive())。")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(theme.textSecondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            SettingsSection(title: "实现说明") {
                VStack(alignment: .leading, spacing: 9) {
                    InfoLine(text: "公共系统接口：IOPMAssertion、IOBluetooth、CoreAudio、CoreGraphics、CGEventTap、SMAppService、Finder / Dock / WindowManager 偏好设置与 System Events 脚本。")
                    InfoLine(text: "私有或受限接口：夜览与原彩使用 CoreBrightness 动态调用；锁屏使用 login.framework 的 SACLockScreenImmediate；专注模式依赖快捷指令；低电量模式需要管理员密码。不可用时会禁用开关并说明原因。")
                    InfoLine(text: "外观降级：macOS 26 及以上使用系统 Liquid Glass；macOS 15–25 使用 NSVisualEffectView 与超薄材质，保持相同的布局、圆角与色调。")
                }
            }

            HStack(spacing: 10) {
                FlatGlassButton(title: "退出 OneSwitch", systemImage: "power", prominent: true) {
                    NSApp.terminate(nil)
                }
                FlatGlassButton(title: "重置所有设置", systemImage: "arrow.counterclockwise") {
                    withAnimation(.easeOut(duration: 0.2)) {
                        model.resetAllSettings()
                    }
                    manager.showToast("已恢复默认设置", style: .success)
                }
            }

            Text("Copyright © 2026 OneSwitch contributors · 独立实现，与 Fireball Studio 无关。")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(theme.textTertiary)
        }
    }
}

private struct InfoLine: View {
    let text: String
    @EnvironmentObject private var model: AppModel
    private var theme: Theme { Theme(appearance: model.appearance) }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(theme.accent.opacity(0.9))
                .frame(width: 4, height: 4)
                .padding(.top, 7)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(theme.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
