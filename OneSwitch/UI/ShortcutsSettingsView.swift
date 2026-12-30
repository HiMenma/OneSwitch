import SwiftUI

struct ShortcutsSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var hoveringID: SwitchID?

    private var theme: Theme { Theme(appearance: model.appearance) }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            SettingsSection(
                title: L10n.t("shortcuts.section.title"),
                caption: L10n.t("shortcuts.section.caption")
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    if let noticeKey = model.shortcutNoticeKey {
                        HStack(spacing: 7) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(theme.danger)
                            Text(L10n.t(noticeKey))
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
