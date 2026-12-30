import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel!
    private var manager: SwitchManager!
    private var hotKeyCenter: HotKeyCenter!
    private var panelController: PanelController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        try? FileManager.default.removeItem(atPath: "/tmp/oneswitch-debug.log")
        DebugLog.write("didFinishLaunching args=\(CommandLine.arguments)")
        NSApp.setActivationPolicy(.accessory)

        let model = AppModel()
        let hotKeyCenter = HotKeyCenter()
        let manager = SwitchManager(model: model)
        self.model = model
        self.hotKeyCenter = hotKeyCenter
        self.manager = manager

        hotKeyCenter.onTrigger = { [weak manager] id in
            Task { @MainActor in
                manager?.triggerFromHotKey(id)
            }
        }
        model.onShortcutsChanged = { [weak hotKeyCenter] combos in
            hotKeyCenter?.reload(combos) ?? [:]
        }
        model.onRecordingChanged = { [weak hotKeyCenter] suspended in
            hotKeyCenter?.setSuspended(suspended)
        }

        let errors = hotKeyCenter.reload(model.shortcuts)
        panelController = PanelController(model: model, manager: manager)
        #if DEBUG
        if CommandLine.arguments.contains("--no-auto-close") {
            panelController.autoCloseDisabled = true
        }
        if let value = argumentValue(after: "--panel-shift"), let shift = Double(value) {
            panelController.horizontalOffset = CGFloat(shift)
        }
        #endif
        manager.startAutoRefresh()

        if !errors.isEmpty {
            let titles = errors.keys.map { SwitchCatalog.definition(for: $0).title }
                .joined(separator: L10n.t("common.listSeparator"))
            manager.showToast(L10n.f("toast.shortcutsFailed", titles), style: .error)
        }

        applyDebugLaunchArguments()
    }

    func applicationWillTerminate(_ notification: Notification) {
        manager?.shutdown()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func applyDebugLaunchArguments() {
        let args = CommandLine.arguments

        #if DEBUG
        if let value = argumentValue(after: "--tone"), let tone = PanelAppearance.Tone(rawValue: value) {
            model.appearance.tone = tone
        }
        if let value = argumentValue(after: "--style"), let style = PanelAppearance.GlassStyle(rawValue: value) {
            model.appearance.style = style
        }
        if let value = argumentValue(after: "--tint"), let tint = Double(value) {
            model.appearance.tintStrength = min(max(tint, 0), 1)
        }
        #endif

        var route: PanelRoute?
        var tab: SettingsTab?
        if args.contains("--show-panel") {
            route = .panel
        } else if args.contains("--show-resolution") {
            route = .resolution
        } else if args.contains("--show-settings") {
            route = .settings
            if let value = argumentValue(after: "--show-settings"), let parsed = SettingsTab(rawValue: value) {
                tab = parsed
            }
        }

        guard let route else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            DebugLog.write("launch-arg show \(String(describing: route))")
            self?.panelController.showPanel(route: route, tab: tab)
        }
    }

    private func argumentValue(after flag: String) -> String? {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: flag), args.indices.contains(index + 1) else { return nil }
        let value = args[index + 1]
        return value.hasPrefix("--") ? nil : value
    }
}
