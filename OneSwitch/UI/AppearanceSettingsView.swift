import SwiftUI

struct AppearanceSettingsView: View {
    @EnvironmentObject private var model: AppModel

    private var theme: Theme { Theme(appearance: model.appearance) }

    private var styleBinding: Binding<PanelAppearance.GlassStyle> {
        Binding(
            get: { model.appearance.style },
            set: { model.appearance.style = $0 }
        )
    }

    private var toneBinding: Binding<PanelAppearance.Tone> {
        Binding(
            get: { model.appearance.tone },
            set: { model.appearance.tone = $0 }
        )
    }

    private var tintBinding: Binding<Double> {
        Binding(
            get: { model.appearance.tintStrength },
            set: { model.appearance.tintStrength = $0 }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 30) {
            SettingsSection(
                title: "玻璃外观",
                caption: "面板是一块玻璃板：标题、图标与状态文字压在玻璃下，只有开关、滑块与按钮浮在玻璃上。更改会立即应用。"
            ) {
                VStack(spacing: 16) {
                    SettingsRow(
                        title: "质感",
                        detail: "通透（Clear）保留更多桌面折射；着色（Tinted）在玻璃里加入一层茶色。"
                    ) {
                        GlassSegmentedControl(
                            options: PanelAppearance.GlassStyle.allCases,
                            label: { "\($0.title) \($0.englishTitle)" },
                            selection: styleBinding
                        )
                        .frame(width: 236)
                    }

                    SettingsRow(
                        title: "明暗",
                        detail: "墨镜（Dark）用深色晕染保证白字在深浅壁纸上都可读；雾面（Light）使用浅色茶乳玻璃与深色文字。"
                    ) {
                        GlassSegmentedControl(
                            options: PanelAppearance.Tone.allCases,
                            label: { "\($0.title) \($0.englishTitle)" },
                            selection: toneBinding
                        )
                        .frame(width: 236)
                    }

                    SettingsRow(
                        title: "色调浓度",
                        detail: "同时控制茶色与暗化的深浅。数值越高，玻璃越沉、文字对比越强。"
                    ) {
                        HStack(spacing: 10) {
                            GlassSlider(value: tintBinding)
                                .frame(width: 190)
                            Text("\(Int((model.appearance.tintStrength * 100).rounded()))%")
                                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                .foregroundStyle(theme.textPrimary)
                                .frame(width: 38, alignment: .trailing)
                        }
                    }
                }
            }

            SettingsSection(
                title: "材质与动效",
                caption: "macOS 26 及以上使用 SwiftUI 的 .glassEffect(.clear.interactive(), in: ...) 呈现折射与按压反馈；macOS 15–25 自动降级为 NSVisualEffectView 超薄材质，并保留连续圆角超椭圆面板、同心圆角、间距与茶色晕染。面板与设置页共用同一块玻璃，窗口尺寸变化时玻璃连续展开或收拢。"
            ) {
                EmptyView()
            }

            HStack(spacing: 10) {
                FlatGlassButton(title: "恢复默认外观", systemImage: "arrow.counterclockwise") {
                    model.resetAppearance()
                }
            }
        }
    }
}
