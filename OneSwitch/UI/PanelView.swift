import SwiftUI

struct PanelView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var manager: SwitchManager
    @State private var hoveringSettings = false

    private var theme: Theme { Theme(appearance: model.appearance) }
    private var visible: [SwitchID] { model.visibleSwitches() }

    private let columns = [
        GridItem(.flexible(minimum: 0, maximum: .infinity), spacing: 6, alignment: .top),
        GridItem(.flexible(minimum: 0, maximum: .infinity), spacing: 6, alignment: .top)
    ]

    private var activeCount: Int {
        visible.filter { manager.snapshot(for: $0).isOn && SwitchCatalog.definition(for: $0).kind != .action }.count
    }

    private var statusLine: String {
        if activeCount > 0 {
            let key = activeCount == 1 ? "panel.status.active.one" : "panel.status.active.other"
            return L10n.f(key, activeCount)
        }
        return L10n.t("panel.status.idle")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            if visible.isEmpty {
                emptyState
            } else {
                LazyVGrid(columns: columns, spacing: PanelMetrics.rowSpacing) {
                    ForEach(visible) { id in
                        SwitchCell(
                            definition: SwitchCatalog.definition(for: id),
                            snapshot: manager.snapshot(for: id),
                            action: { manager.toggle(id) }
                        )
                        .id(id)
                    }
                }
                .padding(.top, PanelMetrics.gridTop)
            }

            Spacer(minLength: 0)

            footer
        }
        .padding(.horizontal, PanelMetrics.horizontalPadding)
        .padding(.top, PanelMetrics.topPadding)
        .padding(.bottom, PanelMetrics.bottomPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("OneSwitch")
                    .font(.system(size: 25, weight: .bold))
                    .tracking(-0.4)
                    .foregroundStyle(theme.textPrimary)
                Text(statusLine)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(theme.textSecondary)
                    .contentTransition(.numericText())
            }
            Spacer(minLength: 8)
            GlassIconButton(systemName: "gearshape.fill", label: L10n.t("panel.settingsButton"), size: 36, iconSize: 14) {
                model.openSettings()
            }
        }
        .frame(height: PanelMetrics.headerHeight)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.t("panel.empty.title"))
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(theme.textPrimary)
            Text(L10n.t("panel.empty.detail"))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                model.openSettings(tab: .switches)
            } label: {
                Text(L10n.t("panel.empty.openSettings"))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(theme.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background {
                        GlassSurface(shape: Capsule(style: .continuous), interactive: true, fill: theme.controlFill)
                    }
                    .contentShape(Capsule(style: .continuous))
            }
            .buttonStyle(PressScaleStyle(scale: 0.95))
        }
        .padding(.top, PanelMetrics.gridTop)
        .frame(height: 110, alignment: .topLeading)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Text(L10n.t("panel.footer.sync"))
            Spacer(minLength: 8)
            Text(L10n.t("panel.footer.quit"))
        }
        .font(.system(size: 10.5, weight: .medium))
        .foregroundStyle(theme.textTertiary)
        .frame(height: PanelMetrics.footerHeight)
        .padding(.top, PanelMetrics.footerGap)
    }
}
