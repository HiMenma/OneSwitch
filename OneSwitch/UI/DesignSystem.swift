import SwiftUI
import AppKit

// MARK: - Theme

struct Theme {
    let appearance: PanelAppearance

    var isDark: Bool { appearance.tone == .dark }
    var isTinted: Bool { appearance.style == .tinted }
    var tint: Double { min(max(appearance.tintStrength, 0), 1) }

    var textPrimary: Color {
        isDark ? Color.white.opacity(0.96) : Color(red: 0.11, green: 0.095, blue: 0.08).opacity(0.96)
    }

    var textSecondary: Color {
        isDark ? Color.white.opacity(0.60) : Color(red: 0.11, green: 0.095, blue: 0.08).opacity(0.60)
    }

    var textTertiary: Color {
        isDark ? Color.white.opacity(0.38) : Color(red: 0.11, green: 0.095, blue: 0.08).opacity(0.38)
    }

    var accent: Color {
        isDark
            ? Color(red: 1.0, green: 0.69, blue: 0.30)
            : Color(red: 0.76, green: 0.40, blue: 0.06)
    }

    var danger: Color {
        isDark
            ? Color(red: 1.0, green: 0.54, blue: 0.46)
            : Color(red: 0.78, green: 0.24, blue: 0.16)
    }

    var success: Color {
        isDark
            ? Color(red: 0.48, green: 0.86, blue: 0.64)
            : Color(red: 0.11, green: 0.48, blue: 0.29)
    }

    var hover: Color {
        isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.055)
    }

    var controlFill: Color {
        isDark ? Color.white.opacity(0.05) : Color.white.opacity(0.24)
    }

    var trackOff: Color {
        isDark ? Color.white.opacity(0.13) : Color.black.opacity(0.14)
    }

    var trackOn: Color {
        accent
    }

    var knobOverlay: Color {
        isDark ? Color.white.opacity(0.16) : Color.white.opacity(0.58)
    }

    var fieldBackground: Color {
        isDark ? Color.white.opacity(0.075) : Color.black.opacity(0.06)
    }

    var panelShadow: Color {
        isDark ? Color.black.opacity(0.42) : Color.black.opacity(0.22)
    }

    var toastBackground: Color {
        isDark
            ? Color(red: 0.10, green: 0.085, blue: 0.07).opacity(0.93)
            : Color(red: 0.98, green: 0.965, blue: 0.94).opacity(0.95)
    }

    var panelGradient: LinearGradient {
        let t = tint
        let top: Color
        let bottom: Color

        if isDark {
            if isTinted {
                let a = lerp(0.44, 0.72, t)
                top = Color(red: 0.33, green: 0.225, blue: 0.13).opacity(a)
                bottom = Color(red: 0.085, green: 0.06, blue: 0.04).opacity(min(0.86, a + 0.08))
            } else {
                let a = lerp(0.30, 0.58, t)
                top = Color(red: 0.13, green: 0.115, blue: 0.10).opacity(a)
                bottom = Color(red: 0.025, green: 0.02, blue: 0.018).opacity(min(0.80, a + 0.08))
            }
        } else {
            if isTinted {
                let a = lerp(0.44, 0.72, t)
                top = Color(red: 1.0, green: 0.93, blue: 0.82).opacity(a)
                bottom = Color(red: 0.90, green: 0.81, blue: 0.67).opacity(min(0.86, a + 0.08))
            } else {
                let a = lerp(0.32, 0.60, t)
                top = Color.white.opacity(a)
                bottom = Color(red: 0.86, green: 0.84, blue: 0.80).opacity(min(0.82, a + 0.08))
            }
        }

        return LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + (b - a) * t
    }
}

// MARK: - Metrics

enum PanelMetrics {
    static let panelWidth: CGFloat = 440
    static let settingsWidth: CGFloat = 660
    static let settingsHeight: CGFloat = 640
    static let resolutionHeight: CGFloat = 560
    static let panelCornerRadius: CGFloat = 42

    static let horizontalPadding: CGFloat = 22
    static let cellHeight: CGFloat = 52
    static let rowSpacing: CGFloat = 4
    static let headerHeight: CGFloat = 48
    static let topPadding: CGFloat = 20
    static let bottomPadding: CGFloat = 18
    static let gridTop: CGFloat = 14
    static let footerHeight: CGFloat = 14
    static let footerGap: CGFloat = 10

    static func rows(for count: Int) -> Int {
        max(1, Int(ceil(Double(count) / 2.0)))
    }

    static func panelHeight(for count: Int) -> CGFloat {
        if count == 0 {
            return topPadding + headerHeight + gridTop + 110 + footerGap + footerHeight + bottomPadding
        }
        let rowCount = CGFloat(rows(for: count))
        let gridHeight = rowCount * cellHeight + (rowCount - 1) * rowSpacing
        return topPadding + headerHeight + gridTop + gridHeight + footerGap + footerHeight + bottomPadding
    }

    static func size(for route: PanelRoute, visibleCount: Int) -> CGSize {
        switch route {
        case .panel:
            return CGSize(width: panelWidth, height: panelHeight(for: visibleCount))
        case .settings:
            return CGSize(width: settingsWidth, height: settingsHeight)
        case .resolution:
            return CGSize(width: panelWidth, height: resolutionHeight)
        }
    }
}

// MARK: - Shapes

/// A superellipse (squircle) with exponent around 4, used for the main glass slab.
struct Superellipse: Shape {
    var exponent: CGFloat = 4.2
    var steps: Int = 180

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let a = rect.width / 2
        let b = rect.height / 2
        let cx = rect.midX
        let cy = rect.midY
        let power = 2 / exponent
        for index in 0...steps {
            let angle = CGFloat(index) / CGFloat(steps) * 2 * .pi
            let cosine = cos(angle)
            let sine = sin(angle)
            let x = cx + a * (cosine >= 0 ? 1 : -1) * pow(abs(cosine), power)
            let y = cy + b * (sine >= 0 ? 1 : -1) * pow(abs(sine), power)
            let point = CGPoint(x: x, y: y)
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}

/// Continuous-corner rounded rectangle (Apple's squircle-style corner curve).
struct Squircle: Shape {
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect)
    }
}

// MARK: - Glass surfaces

struct GlassSurface<S: Shape>: View {
    let shape: S
    var interactive: Bool = true
    var fill: Color = .clear

    var body: some View {
        if #available(macOS 26.0, *) {
            shape
                .fill(fill)
                .glassEffect(interactive ? Glass.clear.interactive() : Glass.clear, in: shape)
        } else {
            shape
                .fill(.ultraThinMaterial)
                .overlay { shape.fill(fill) }
                .overlay {
                    shape.stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.34), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
                }
                .shadow(color: .black.opacity(0.20), radius: 10, y: 4)
        }
    }
}

struct PanelSlab: View {
    let theme: Theme

    var body: some View {
        if #available(macOS 26.0, *) {
            Squircle(radius: PanelMetrics.panelCornerRadius)
                .fill(theme.panelGradient)
                .glassEffect(.clear, in: Squircle(radius: PanelMetrics.panelCornerRadius))
                .clipShape(Squircle(radius: PanelMetrics.panelCornerRadius))
                .shadow(color: theme.panelShadow, radius: 30, y: 14)
        } else {
            ZStack {
                VisualEffectView(material: .hudWindow, blendingMode: .behindWindow)
                theme.panelGradient
            }
            .clipShape(Squircle(radius: PanelMetrics.panelCornerRadius))
            .overlay {
                Squircle(radius: PanelMetrics.panelCornerRadius).stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.26), Color.white.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.8
                )
            }
            .shadow(color: theme.panelShadow, radius: 28, y: 12)
        }
    }
}

struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = false
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

// MARK: - Button styles

struct PressScaleStyle: ButtonStyle {
    var scale: CGFloat = 0.96
    var pressedOpacity: Double = 1.0

    func makeBody(configuration: Configuration) -> some View {
        PressScaleBody(configuration: configuration, scale: scale, pressedOpacity: pressedOpacity)
    }

    struct PressScaleBody: View {
        let configuration: Configuration
        let scale: CGFloat
        let pressedOpacity: Double
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? scale : 1)
                .opacity(configuration.isPressed ? pressedOpacity : 1)
                .animation(
                    reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.72),
                    value: configuration.isPressed
                )
        }
    }
}

// MARK: - Reusable controls

struct GlassIconButton: View {
    let systemName: String
    let label: String
    var size: CGFloat = 36
    var iconSize: CGFloat = 14
    let action: () -> Void

    @EnvironmentObject private var model: AppModel
    @State private var hovering = false

    private var theme: Theme { Theme(appearance: model.appearance) }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: iconSize, weight: .bold))
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(theme.textPrimary)
                .frame(width: size, height: size)
                .background {
                    GlassSurface(shape: Circle(), interactive: true, fill: theme.controlFill)
                }
                .overlay {
                    Circle()
                        .fill(theme.hover.opacity(hovering ? 1 : 0))
                }
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.92))
        .onHover { value in
            withAnimation(.easeOut(duration: 0.14)) { hovering = value }
        }
        .accessibilityLabel(label)
        .help(label)
    }
}

struct GlassToggle: View {
    let isOn: Bool
    let isBusy: Bool
    let isEnabled: Bool
    let theme: Theme

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule(style: .continuous)
                .fill(isOn ? theme.trackOn : theme.trackOff)
                .frame(width: 42, height: 25)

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
            .frame(width: 21, height: 21)
            .padding(2)
            .shadow(color: Color.black.opacity(theme.isDark ? 0.38 : 0.20), radius: 3, y: 1)
        }
        .frame(width: 42, height: 25)
        .opacity(isEnabled ? 1 : 0.42)
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: isOn)
        .allowsHitTesting(false)
    }
}

struct ActionChip: View {
    let triggered: Bool
    let theme: Theme

    var body: some View {
        ZStack {
            GlassSurface(shape: Circle(), interactive: true, fill: theme.controlFill)
            Image(systemName: triggered ? "checkmark" : "arrow.up.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(triggered ? theme.accent : theme.textPrimary.opacity(0.86))
        }
        .frame(width: 28, height: 28)
        .animation(.spring(response: 0.26, dampingFraction: 0.78), value: triggered)
        .allowsHitTesting(false)
    }
}

struct PickerChip: View {
    let theme: Theme

    var body: some View {
        ZStack {
            GlassSurface(shape: Circle(), interactive: true, fill: theme.controlFill)
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(theme.textPrimary.opacity(0.86))
        }
        .frame(width: 28, height: 28)
        .allowsHitTesting(false)
    }
}
