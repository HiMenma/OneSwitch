import SwiftUI
import AppKit

struct AboutSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var manager: SwitchManager

    private var theme: Theme { Theme(appearance: model.appearance) }

    private var version: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return L10n.f("about.version", short, build)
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
                    Text(L10n.f("about.subtitle", version))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(theme.textSecondary)
                }
            }

            Text(L10n.t("about.description"))
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(theme.textSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            SettingsSection(title: L10n.t("about.section.design")) {
                Text(L10n.t("about.design.text"))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(theme.textSecondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            SettingsSection(title: L10n.t("about.section.implementation")) {
                VStack(alignment: .leading, spacing: 9) {
                    InfoLine(text: L10n.t("about.impl.1"))
                    InfoLine(text: L10n.t("about.impl.2"))
                    InfoLine(text: L10n.t("about.impl.3"))
                }
            }

            HStack(spacing: 10) {
                FlatGlassButton(title: L10n.t("about.quit"), systemImage: "power", prominent: true) {
                    NSApp.terminate(nil)
                }
                FlatGlassButton(title: L10n.t("about.resetAll"), systemImage: "arrow.counterclockwise") {
                    withAnimation(.easeOut(duration: 0.2)) {
                        model.resetAllSettings()
                    }
                    manager.showToast(L10n.t("about.resetToast"), style: .success)
                }
            }

            Text(L10n.t("about.copyright"))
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
