import SwiftUI
import UniformTypeIdentifiers

struct SwitchesSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var dragging: SwitchID?

    private var theme: Theme { Theme(appearance: model.appearance) }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            SettingsSection(
                title: L10n.t("switches.section.title"),
                caption: L10n.f(
                    "switches.section.caption",
                    model.visibleSwitches().count,
                    model.order.count
                )
            ) {
                VStack(spacing: 2) {
                    ForEach(model.order) { id in
                        ReorderRow(
                            id: id,
                            isVisible: !model.hidden.contains(id),
                            canMoveUp: model.order.firstIndex(of: id) ?? 0 > 0,
                            canMoveDown: (model.order.firstIndex(of: id) ?? 0) < model.order.count - 1,
                            theme: theme,
                            moveUp: { model.move(id, by: -1) },
                            moveDown: { model.move(id, by: 1) },
                            toggleVisibility: { model.toggleVisibility(id) }
                        )
                        .onDrag {
                            dragging = id
                            let current = id
                            DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
                                if dragging == current { dragging = nil }
                            }
                            return NSItemProvider(object: id.rawValue as NSString)
                        }
                        .onDrop(
                            of: [UTType.text],
                            delegate: ReorderDropDelegate(item: id, order: $model.order, dragging: $dragging)
                        )
                    }
                }
            }

            HStack(spacing: 10) {
                FlatGlassButton(title: L10n.t("switches.showAll"), systemImage: "eye.fill") {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                        model.showAllSwitches()
                    }
                }
                FlatGlassButton(title: L10n.t("switches.restoreOrder"), systemImage: "arrow.counterclockwise") {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                        model.order = SwitchCatalog.defaultOrder
                    }
                }
            }
        }
    }
}

private struct ReorderRow: View {
    let id: SwitchID
    let isVisible: Bool
    let canMoveUp: Bool
    let canMoveDown: Bool
    let theme: Theme
    let moveUp: () -> Void
    let moveDown: () -> Void
    let toggleVisibility: () -> Void

    @State private var hovering = false

    private var definition: SwitchDefinition { SwitchCatalog.definition(for: id) }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(theme.textTertiary)
                .frame(width: 16)
                .help(L10n.t("switches.dragHelp"))

            Image(systemName: definition.symbol)
                .font(.system(size: 14, weight: .semibold))
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(isVisible ? theme.textPrimary.opacity(0.86) : theme.textTertiary)
                .frame(width: 22)

            Text(definition.title)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(isVisible ? theme.textPrimary : theme.textSecondary)
                .lineLimit(1)

            Spacer(minLength: 8)

            MiniIconButton(systemName: "chevron.up", label: L10n.f("switches.moveUp", definition.title), enabled: canMoveUp, theme: theme, action: moveUp)
            MiniIconButton(systemName: "chevron.down", label: L10n.f("switches.moveDown", definition.title), enabled: canMoveDown, theme: theme, action: moveDown)
            MiniIconButton(
                systemName: isVisible ? "eye.fill" : "eye.slash.fill",
                label: isVisible ? L10n.f("switches.hide", definition.title) : L10n.f("switches.show", definition.title),
                enabled: true,
                highlighted: isVisible,
                theme: theme,
                action: toggleVisibility
            )
        }
        .padding(.horizontal, 10)
        .frame(height: 40)
        .background {
            Squircle(radius: 12)
                .fill(theme.hover.opacity(hovering ? 1 : 0))
        }
        .contentShape(Squircle(radius: 12))
        .onHover { value in
            withAnimation(.easeOut(duration: 0.14)) { hovering = value }
        }
    }
}

private struct MiniIconButton: View {
    let systemName: String
    let label: String
    let enabled: Bool
    var highlighted: Bool = false
    let theme: Theme
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 28, height: 28)
                .background {
                    Circle().fill(theme.hover.opacity(hovering && enabled ? 1 : 0))
                }
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.9))
        .disabled(!enabled)
        .onHover { value in
            withAnimation(.easeOut(duration: 0.12)) { hovering = value }
        }
        .accessibilityLabel(label)
        .help(label)
    }

    private var color: Color {
        guard enabled else { return theme.textTertiary.opacity(0.45) }
        if highlighted { return theme.textPrimary.opacity(0.86) }
        return theme.textSecondary
    }
}

private struct ReorderDropDelegate: DropDelegate {
    let item: SwitchID
    @Binding var order: [SwitchID]
    @Binding var dragging: SwitchID?

    func validateDrop(info: DropInfo) -> Bool {
        dragging != nil
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func dropEntered(info: DropInfo) {
        guard let dragging,
              dragging != item,
              let from = order.firstIndex(of: dragging),
              let to = order.firstIndex(of: item) else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            order.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        return true
    }
}
