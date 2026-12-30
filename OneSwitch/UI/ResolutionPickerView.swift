import SwiftUI

struct ResolutionPickerView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var manager: SwitchManager

    private var theme: Theme { Theme(appearance: model.appearance) }

    private let columns = [
        GridItem(.flexible(minimum: 0, maximum: .infinity), spacing: 6, alignment: .top),
        GridItem(.flexible(minimum: 0, maximum: .infinity), spacing: 6, alignment: .top)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            if manager.resolutionOptions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("没有可用的分辨率选项")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(theme.textPrimary)
                    Text("系统没有返回主显示器的可用模式，可能当前处于镜像或远程会话。")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 24)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(columns: columns, spacing: 4) {
                        ForEach(manager.resolutionOptions) { option in
                            ResolutionModeCell(
                                option: option,
                                isCurrent: option.id == manager.currentResolutionID,
                                theme: theme,
                                action: { manager.selectResolution(option.id) }
                            )
                        }
                    }
                    .padding(.top, 18)
                    .padding(.bottom, 6)
                }
            }

            Spacer(minLength: 0)

            Text(footerText)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(theme.textTertiary)
                .frame(height: PanelMetrics.footerHeight)
                .padding(.top, PanelMetrics.footerGap)
        }
        .padding(.horizontal, PanelMetrics.horizontalPadding)
        .padding(.top, PanelMetrics.topPadding)
        .padding(.bottom, PanelMetrics.bottomPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            manager.refreshResolutionOptions()
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            GlassIconButton(systemName: "chevron.left", label: "返回开关面板", size: 36, iconSize: 13) {
                model.closeResolutionPicker()
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("屏幕分辨率")
                    .font(.system(size: 20, weight: .bold))
                    .tracking(-0.2)
                    .foregroundStyle(theme.textPrimary)
                Text("主显示器 · \(manager.snapshot(for: .screenResolution).subtitle)")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(theme.textSecondary)
            }
            Spacer(minLength: 8)
        }
        .frame(height: PanelMetrics.headerHeight)
    }

    private var footerText: String {
        if manager.resolutionOptions.count <= 1 {
            return "当前显示器只提供一种可用分辨率"
        }
        return "选择后立即生效 · 由 CoreGraphics 提供"
    }
}

private struct ResolutionModeCell: View {
    let option: DisplayModeOption
    let isCurrent: Bool
    let theme: Theme
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(option.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isCurrent ? theme.accent : theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.86)
                    Text(option.detail)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(theme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.80)
                }
                Spacer(minLength: 2)
                if isCurrent {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(theme.accent)
                }
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 42, maxHeight: 42, alignment: .leading)
            .background {
                Squircle(radius: 13)
                    .fill(theme.hover.opacity(isCurrent || hovering ? 1 : 0))
            }
            .contentShape(Squircle(radius: 13))
        }
        .buttonStyle(PressScaleStyle(scale: 0.975))
        .onHover { value in
            withAnimation(.easeOut(duration: 0.14)) { hovering = value }
        }
        .accessibilityLabel("\(option.title)，\(option.detail)")
        .accessibilityValue(isCurrent ? "当前分辨率" : "可切换")
    }
}
