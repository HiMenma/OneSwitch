import SwiftUI

struct ShortcutsSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var hoveringID: SwitchID?

    private var theme: Theme { Theme(appearance: model.appearance) }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            SettingsSection(
                title: "全局快捷键",
                caption: "点击右侧胶囊后按下新的组合键；按 Esc 取消，按 Delete 清除。至少需要一个修饰键（F1–F20 可单独使用）。快捷键由 Carbon 全局注册，不需要辅助功能权限；若组合被系统占用，会保留原设置并提示。"
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    if let notice = model.shortcutNotice {
                        HStack(spacing: 7) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(theme.danger)
                            Text(notice)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(theme.danger)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background {
                            Squircle(radius: 12).fill(theme.danger.opacity(0.10))
                        }
                    }

                    VStack(spacing: 2) {
                        ForEach(model.order) { id in
                            let definition = SwitchCatalog.definition(for: id)
                            HStack(spacing: 10) {
                                Image(systemName: definition.symbol)
                                    .font(.system(size: 14, weight: .semibold))
                                    .symbolRenderingMode(.monochrome)
                                    .foregroundStyle(model.shortcuts[id] == nil ? theme.textTertiary : theme.textPrimary.opacity(0.86))
                                    .frame(width: 22)
                                Text(definition.title)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(theme.textPrimary)
                                Spacer(minLength: 8)
                                ShortcutRecorderButton(combo: model.shortcuts[id]) { combo in
                                    model.setShortcut(combo, for: id)
                                }
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 42)
                            .background {
                                Squircle(radius: 12)
                                    .fill(theme.hover.opacity(hoveringID == id ? 1 : 0))
                            }
                            .contentShape(Squircle(radius: 12))
                            .onHover { value in
                                withAnimation(.easeOut(duration: 0.12)) {
                                    hoveringID = value ? id : (hoveringID == id ? nil : hoveringID)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
