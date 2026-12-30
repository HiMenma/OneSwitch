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
                title: L10n.t("appearance.section.glass"),
                caption: L10n.t("appearance.section.glass.caption")
            ) {
                VStack(spacing: 16) {
                    SettingsRow(
                        title: L10n.t("appearance.style.title"),
                        detail: L10n.t("appearance.style.detail")
                    ) {
                        GlassSegmentedControl(
                            options: PanelAppearance.GlassStyle.allCases,
                            label: { $0.title },
                            selection: styleBinding
                        )
                        .frame(width: 236)
                    }

                    SettingsRow(
                        title: L10n.t("appearance.tone.title"),
                        detail: L10n.t("appearance.tone.detail")
                    ) {
                        GlassSegmentedControl(
                            options: PanelAppearance.Tone.allCases,
                            label: { $0.title },
                            selection: toneBinding
                        )
                        .frame(width: 236)
                    }

                    SettingsRow(
                        title: L10n.t("appearance.tint.title"),
                        detail: L10n.t("appearance.tint.detail")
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
                title: L10n.t("appearance.section.material"),
                caption: L10n.t("appearance.section.material.caption")
            ) {
                EmptyView()
            }

            HStack(spacing: 10) {
                FlatGlassButton(title: L10n.t("appearance.reset"), systemImage: "arrow.counterclockwise") {
                    model.resetAppearance()
                }
            }
        }
    }
}
