import SwiftUI
import AppKit

struct ToastView: View {
    let toast: ToastMessage
    let onDismiss: () -> Void

    @EnvironmentObject private var model: AppModel

    private var theme: Theme { Theme(appearance: model.appearance) }

    private var iconName: String {
        switch toast.style {
        case .error: return "exclamationmark.triangle.fill"
        case .success: return "checkmark.circle.fill"
        case .info: return "info.circle.fill"
        }
    }

    private var iconColor: Color {
        switch toast.style {
        case .error: return theme.danger
        case .success: return theme.success
        case .info: return theme.accent
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: iconName)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(iconColor)
                .padding(.top, 1)

            Text(toast.text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 4)

            if let title = toast.actionTitle, let url = toast.actionURL {
                Button {
                    NSWorkspace.shared.open(url)
                } label: {
                    Text(title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(theme.accent)
                        .padding(.horizontal, 8)
                        .frame(height: 24)
                        .background {
                            GlassSurface(shape: Capsule(style: .continuous), interactive: true, fill: theme.controlFill)
                        }
                        .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(PressScaleStyle(scale: 0.94))
            }

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(theme.textSecondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t("toast.dismiss"))
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 10)
        .background {
            ZStack {
                Squircle(radius: 20).fill(.ultraThinMaterial)
                Squircle(radius: 20).fill(theme.toastBackground)
            }
            .overlay {
                Squircle(radius: 20)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(theme.isDark ? 0.22 : 0.55), Color.white.opacity(0.04)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
            }
            .shadow(color: Color.black.opacity(theme.isDark ? 0.36 : 0.16), radius: 18, y: 8)
        }
        .frame(maxWidth: 380)
    }
}
