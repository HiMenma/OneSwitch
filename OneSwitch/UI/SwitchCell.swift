import SwiftUI

struct SwitchCell: View {
    let definition: SwitchDefinition
    let snapshot: SwitchSnapshot
    let action: () -> Void

    @EnvironmentObject private var model: AppModel
    @State private var hovering = false

    private var theme: Theme { Theme(appearance: model.appearance) }

    private var isOn: Bool { snapshot.isOn }

    private var iconColor: Color {
        if snapshot.isUnavailable { return theme.textTertiary }
        if snapshot.isBusy { return theme.textSecondary }
        if isOn || snapshot.transientSuccess { return theme.accent }
        return theme.textPrimary.opacity(theme.isDark ? 0.78 : 0.74)
    }

    private var subtitleColor: Color {
        if snapshot.isUnavailable { return theme.textTertiary }
        if snapshot.transientSuccess { return theme.accent }
        if isOn { return theme.textPrimary.opacity(0.74) }
        return theme.textSecondary
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: definition.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(iconColor)
                    .frame(width: 24, height: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(definition.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(snapshot.isUnavailable ? theme.textSecondary : theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.86)
                    Text(snapshot.subtitle)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(subtitleColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.80)
                }

                Spacer(minLength: 2)

                trailingControl
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: PanelMetrics.cellHeight, maxHeight: PanelMetrics.cellHeight, alignment: .leading)
            .background {
                Squircle(radius: 16)
                    .fill(theme.hover.opacity(hovering ? 1 : 0))
            }
            .contentShape(Squircle(radius: 16))
        }
        .buttonStyle(PressScaleStyle(scale: 0.975))
        .disabled(snapshot.isBusy)
        .opacity(snapshot.isBusy ? 0.64 : 1)
        .onHover { value in
            withAnimation(.easeOut(duration: 0.14)) { hovering = value }
        }
        .accessibilityLabel(definition.title)
        .accessibilityValue(accessibilityValue)
    }

    @ViewBuilder
    private var trailingControl: some View {
        switch definition.kind {
        case .toggle:
            GlassToggle(
                isOn: isOn,
                isBusy: snapshot.isBusy,
                isEnabled: !snapshot.isUnavailable,
                theme: theme
            )
        case .action:
            ActionChip(triggered: snapshot.transientSuccess || isOn, theme: theme)
        case .picker:
            PickerChip(theme: theme)
        }
    }

    private var accessibilityValue: String {
        if snapshot.isUnavailable { return L10n.f("switch.cell.unavailable", snapshot.subtitle) }
        if snapshot.isBusy { return L10n.t("switch.cell.busy") }
        if definition.kind == .action { return snapshot.subtitle }
        return snapshot.subtitle
    }
}
