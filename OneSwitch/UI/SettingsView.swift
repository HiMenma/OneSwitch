import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var manager: SwitchManager

    private var theme: Theme { Theme(appearance: model.appearance) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 24)
                .padding(.top, 20)

            ScrollView(.vertical, showsIndicators: false) {
                Group {
                    switch model.settingsTab {
                    case .switches:
                        SwitchesSettingsView()
                    case .shortcuts:
                        ShortcutsSettingsView()
                    case .appearance:
                        AppearanceSettingsView()
                    case .general:
                        GeneralSettingsView()
                    case .about:
                        AboutSettingsView()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 18)
                .padding(.bottom, 26)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(model.settingsTab)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            GlassIconButton(systemName: "chevron.left", label: L10n.t("settings.backToPanel"), size: 36, iconSize: 13) {
                model.backToPanel()
            }

            Text(L10n.t("settings.title"))
                .font(.system(size: 21, weight: .bold))
                .tracking(-0.2)
                .foregroundStyle(theme.textPrimary)

            Spacer(minLength: 12)

            HStack(spacing: 1) {
                ForEach(SettingsTab.allCases) { tab in
                    SettingsTabButton(
                        tab: tab,
                        isSelected: model.settingsTab == tab,
                        theme: theme,
                        action: {
                            withAnimation(.easeOut(duration: 0.16)) {
                                model.settingsTab = tab
                            }
                        }
                    )
                }
            }
        }
        .frame(height: PanelMetrics.headerHeight)
    }
}

private struct SettingsTabButton: View {
    let tab: SettingsTab
    let isSelected: Bool
    let theme: Theme
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(tab.title)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? theme.textPrimary : theme.textSecondary)
                Capsule(style: .continuous)
                    .fill(theme.accent)
                    .frame(width: isSelected ? 14 : 4, height: 2)
                    .opacity(isSelected ? 1 : (hovering ? 0.35 : 0))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background {
                Squircle(radius: 12)
                    .fill(theme.hover.opacity(hovering && !isSelected ? 1 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { value in
            withAnimation(.easeOut(duration: 0.14)) { hovering = value }
        }
        .accessibilityLabel(L10n.f("settings.tab.accessibilityLabel", tab.title))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Shared settings pieces

struct SettingsSection<Content: View>: View {
    let title: String
    var caption: String? = nil
    @ViewBuilder var content: () -> Content

    @EnvironmentObject private var model: AppModel
    private var theme: Theme { Theme(appearance: model.appearance) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(theme.textSecondary)
            if let caption {
                Text(caption)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(theme.textSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 2)
            }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SettingsRow<Control: View>: View {
    let title: String
    let detail: String
    @ViewBuilder var control: () -> Control

    @EnvironmentObject private var model: AppModel
    private var theme: Theme { Theme(appearance: model.appearance) }

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                Text(detail)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(theme.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            control()
                .fixedSize(horizontal: true, vertical: false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct FlatGlassButton: View {
    let title: String
    var systemImage: String? = nil
    var prominent: Bool = false
    let action: () -> Void

    @EnvironmentObject private var model: AppModel
    @State private var hovering = false
    private var theme: Theme { Theme(appearance: model.appearance) }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 11, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
            }
            .foregroundStyle(prominent ? (theme.isDark ? Color.black.opacity(0.84) : Color.white) : theme.textPrimary)
            .padding(.horizontal, 14)
            .frame(height: 32)
            .background {
                if prominent {
                    Capsule(style: .continuous).fill(theme.accent)
                } else {
                    GlassSurface(shape: Capsule(style: .continuous), interactive: true, fill: theme.controlFill)
                        .overlay { Capsule(style: .continuous).fill(theme.hover.opacity(hovering ? 1 : 0)) }
                }
            }
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(PressScaleStyle(scale: 0.95))
        .onHover { value in
            withAnimation(.easeOut(duration: 0.14)) { hovering = value }
        }
    }
}

struct GlassSegmentedControl<Option: Hashable>: View {
    let options: [Option]
    let label: (Option) -> String
    @Binding var selection: Option

    @EnvironmentObject private var model: AppModel
    @Namespace private var namespace
    private var theme: Theme { Theme(appearance: model.appearance) }

    private var selectedTextColor: Color {
        theme.isDark ? Color.black.opacity(0.84) : Color.white
    }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.self) { option in
                let selected = option == selection
                Button {
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                        selection = option
                    }
                } label: {
                    Text(label(option))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(selected ? selectedTextColor : theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background {
                            if selected {
                                Capsule(style: .continuous)
                                    .fill(theme.accent)
                                    .matchedGeometryEffect(id: "segment", in: namespace)
                            }
                        }
                        .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background {
            GlassSurface(shape: Capsule(style: .continuous), interactive: false, fill: theme.controlFill)
        }
    }
}

struct GlassSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double> = 0...1

    @EnvironmentObject private var model: AppModel
    private var theme: Theme { Theme(appearance: model.appearance) }

    private var fraction: CGFloat {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return CGFloat(min(max((value - range.lowerBound) / span, 0), 1))
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let thumb: CGFloat = 20
            let usable = max(1, width - thumb)

            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(theme.trackOff)
                    .frame(width: usable, height: 4)
                    .offset(x: thumb / 2)

                Capsule(style: .continuous)
                    .fill(theme.accent)
                    .frame(width: max(0, usable * fraction), height: 4)
                    .offset(x: thumb / 2)

                ZStack {
                    GlassSurface(shape: Circle(), interactive: true, fill: theme.knobOverlay)
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.42), Color.white.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
                .frame(width: thumb, height: thumb)
                .shadow(color: Color.black.opacity(theme.isDark ? 0.36 : 0.18), radius: 3, y: 1)
                .offset(x: usable * fraction)
            }
            .frame(width: width, height: 32)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        let x = min(max(gesture.location.x - thumb / 2, 0), usable)
                        value = range.lowerBound + Double(x / usable) * (range.upperBound - range.lowerBound)
                    }
            )
        }
        .frame(height: 32)
        .accessibilityElement()
        .accessibilityLabel(L10n.t("appearance.tint.title"))
        .accessibilityValue("\(Int((fraction * 100).rounded()))%")
        .accessibilityAdjustableAction { direction in
            let step = (range.upperBound - range.lowerBound) / 20
            switch direction {
            case .increment: value = min(range.upperBound, value + step)
            case .decrement: value = max(range.lowerBound, value - step)
            @unknown default: break
            }
        }
    }
}
