import SwiftUI
import AppKit

struct PanelRootView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var manager: SwitchManager
    @Namespace private var glassNamespace

    private var theme: Theme { Theme(appearance: model.appearance) }

    var body: some View {
        Group {
            if #available(macOS 26.0, *) {
                GlassEffectContainer(spacing: 16) {
                    glassRoot
                }
            } else {
                legacyRoot
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(ClearWindowBackground())
    }

    /// The slab is the view itself, not a sibling behind it: Liquid Glass draws the
    /// material behind the view's content, so text and icons stay perfectly crisp.
    @available(macOS 26.0, *)
    private var glassRoot: some View {
        ZStack(alignment: .topLeading) {
            Squircle(radius: PanelMetrics.panelCornerRadius)
                .fill(theme.panelGradient)
            routeContent
            toastOverlay
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassEffect(.regular, in: Squircle(radius: PanelMetrics.panelCornerRadius))
        .glassEffectID("slab", in: glassNamespace)
        .clipShape(Squircle(radius: PanelMetrics.panelCornerRadius))
    }

    private var legacyRoot: some View {
        ZStack(alignment: .topLeading) {
            PanelSlab(theme: theme)
            routeContent
            toastOverlay
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .matchedGeometryEffect(id: "slab", in: glassNamespace)
    }

    @ViewBuilder
    private var routeContent: some View {
        Group {
            switch model.route {
            case .panel:
                PanelView()
            case .settings:
                SettingsView()
            case .resolution:
                ResolutionPickerView()
            }
        }
        .id(model.route)
        .transition(
            .asymmetric(
                insertion: .opacity.combined(with: .scale(scale: 0.985, anchor: .top)),
                removal: .opacity
            )
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var toastOverlay: some View {
        if let toast = manager.toast {
            ToastView(toast: toast, onDismiss: { manager.dismissToast() })
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(20)
        }
    }
}

/// Makes the hosting window transparent so the glass slab and desktop show through.
struct ClearWindowBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        ClearWindowView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class ClearWindowView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            configure()
        }

        override func layout() {
            super.layout()
            configure()
        }

        private func configure() {
            wantsLayer = true
            layer?.backgroundColor = NSColor.clear.cgColor
            guard let window else { return }
            window.isOpaque = false
            window.backgroundColor = .clear
            if let frameView = window.contentView?.superview {
                frameView.wantsLayer = true
                frameView.layer?.backgroundColor = NSColor.clear.cgColor
            }
        }
    }
}
