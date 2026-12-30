import AppKit
import SwiftUI
import Combine
import QuartzCore

final class PanelWindow: NSPanel {
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        DebugLog.write("PanelWindow.cancelOperation")
        onCancel?()
    }
}

@MainActor
final class PanelController: NSObject {
    private let model: AppModel
    private let manager: SwitchManager

    private var statusItem: NSStatusItem!
    private var panel: PanelWindow!
    private var globalClickMonitor: Any?
    private var cancellables = Set<AnyCancellable>()
    private var currentSize: CGSize = .zero
    private var previousApp: NSRunningApplication?
    var autoCloseDisabled = false
    var horizontalOffset: CGFloat = 0

    init(model: AppModel, manager: SwitchManager) {
        self.model = model
        self.manager = manager
        super.init()
        setupPanel()
        setupStatusItem()
        setupObservers()
        wireModel()
    }

    // MARK: - Setup

    private func setupPanel() {
        let initialSize = PanelMetrics.size(for: .panel, visibleCount: model.visibleSwitches().count)
        currentSize = initialSize
        let panel = PanelWindow(
            contentRect: NSRect(origin: .zero, size: initialSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.animationBehavior = .none
        panel.acceptsMouseMovedEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.appearance = NSAppearance(named: model.appearance.tone == .dark ? .darkAqua : .aqua)
        panel.onCancel = { [weak self] in
            self?.closePanel()
        }

        let root = PanelRootView()
            .environmentObject(model)
            .environmentObject(manager)
        let hosting = NSHostingView(rootView: root)
        hosting.frame = NSRect(origin: .zero, size: initialSize)
        hosting.autoresizingMask = [.width, .height]
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hosting
        self.panel = panel
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = MenuBarIcon.make()
            button.imagePosition = .imageOnly
            button.toolTip = "OneSwitch"
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.setAccessibilityLabel(L10n.t("panel.statusItem.accessibilityLabel"))
        }
        statusItem = item

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            DispatchQueue.main.async {
                self?.handleOutsideClick()
            }
        }
    }

    private func setupObservers() {
        let layoutPublisher = Publishers.MergeMany(
            model.$route.map { _ in () }.eraseToAnyPublisher(),
            model.$order.map { _ in () }.eraseToAnyPublisher(),
            model.$hidden.map { _ in () }.eraseToAnyPublisher()
        )
        layoutPublisher
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.handleLayoutChange()
                }
            }
            .store(in: &cancellables)

        model.$route
            .sink { [weak self] route in
                guard route == .settings else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                    guard let self, let panel = self.panel else { return }
                    if panel.firstResponder is NSTextView {
                        panel.makeFirstResponder(nil)
                    }
                }
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    self?.handleScreenParametersChange()
                }
            }
            .store(in: &cancellables)

        model.$appearance
            .map { $0.tone }
            .removeDuplicates()
            .sink { [weak self] tone in
                DispatchQueue.main.async {
                    self?.panel.appearance = NSAppearance(named: tone == .dark ? .darkAqua : .aqua)
                }
            }
            .store(in: &cancellables)

        model.$language
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.statusItem.button?.setAccessibilityLabel(L10n.t("panel.statusItem.accessibilityLabel"))
                }
            }
            .store(in: &cancellables)
    }

    private func wireModel() {
        model.dismissPanel = { [weak self] in
            self?.closePanel()
        }
        model.openPanel = { [weak self] in
            self?.showPanel(route: .panel)
        }
        model.onResolutionChanged = { [weak self] in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                self?.handleScreenParametersChange()
            }
        }
    }

    // MARK: - Status item actions

    @objc private func statusItemClicked(_ sender: Any?) {
        if let event = NSApp.currentEvent, event.type == .rightMouseUp {
            showContextMenu()
        } else {
            if panel.isVisible {
                closePanel()
            } else {
                showPanel(route: .panel)
            }
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let openItem = NSMenuItem(title: L10n.t("menu.open"), action: #selector(menuOpen), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let settingsItem = NSMenuItem(title: L10n.t("menu.settings"), action: #selector(menuSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let aboutItem = NSMenuItem(title: L10n.t("menu.about"), action: #selector(menuAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: L10n.t("menu.quit"), action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        // Temporarily attach the menu so AppKit anchors it correctly below the
        // status item; a raw popUp(at:) can clip the first item at the screen top.
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuOpen() {
        showPanel(route: .panel)
    }

    @objc private func menuSettings() {
        showPanel(route: .settings)
    }

    @objc private func menuAbout() {
        showPanel(route: .settings, tab: .about)
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }

    // MARK: - Show / close

    func showPanel(route: PanelRoute? = nil, tab: SettingsTab? = nil) {
        DebugLog.write("showPanel route=\(String(describing: route ?? model.route))")
        if let route {
            model.route = route
        }
        if let tab {
            model.settingsTab = tab
        }
        if let front = NSWorkspace.shared.frontmostApplication,
           front.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousApp = front
        }

        model.isPanelVisible = true
        let size = PanelMetrics.size(for: model.route, visibleCount: model.visibleSwitches().count)
        currentSize = size
        positionPanel(size: size, animated: false)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        Task { [weak manager] in
            await manager?.refreshAll()
        }
    }

    func closePanel() {
        DebugLog.write("closePanel visible=\(panel.isVisible) route=\(model.route)")
        guard panel.isVisible else {
            model.isPanelVisible = false
            return
        }
        model.isPanelVisible = false
        panel.orderOut(nil)
        // Clean Screen owns the foreground while its black overlay is up; activating
        // the previous app here would make the overlay resign active and dismiss itself.
        if !manager.isCleanScreenActive, let previous = previousApp, !previous.isTerminated {
            previous.activate()
        }
        previousApp = nil
        if model.route != .panel {
            // Reset silently so the next open starts from the compact panel.
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                model.route = .panel
            }
        }
    }

    private func handleOutsideClick() {
        DebugLog.write("handleOutsideClick visible=\(panel.isVisible) prompting=\(manager.isPrompting) busy=\(manager.isAnyBusy)")
        if autoCloseDisabled { return }
        guard panel.isVisible else { return }
        if manager.isPrompting || manager.isAnyBusy { return }
        closePanel()
    }

    private func handleScreenParametersChange() {
        guard model.isPanelVisible, panel.isVisible else { return }
        let size = PanelMetrics.size(for: model.route, visibleCount: model.visibleSwitches().count)
        currentSize = size
        positionPanel(size: size, animated: false)
    }

    private func handleLayoutChange() {
        guard model.isPanelVisible, panel.isVisible else { return }
        let size = PanelMetrics.size(for: model.route, visibleCount: model.visibleSwitches().count)
        guard size != currentSize else { return }
        currentSize = size
        positionPanel(size: size, animated: true)
    }

    // MARK: - Geometry

    private func positionPanel(size: CGSize, animated: Bool) {
        guard let screen = anchorScreen() else { return }
        let visible = screen.visibleFrame
        let margin: CGFloat = 8
        let anchor = statusItemAnchor()

        var x = anchor.midX - size.width / 2 + horizontalOffset
        x = min(max(x, visible.minX + margin), visible.maxX - size.width - margin)
        let topY = min(anchor.minY - 8, visible.maxY)
        var y = topY - size.height
        if y < visible.minY + margin {
            y = visible.minY + margin
        }
        let frame = NSRect(x: x.rounded(), y: y.rounded(), width: size.width, height: size.height)

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if animated && !reduceMotion {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.36
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.2, 1.0)
                panel.animator().setFrame(frame, display: true)
            }
        } else {
            panel.setFrame(frame, display: true)
        }
    }

    private func statusItemAnchor() -> NSRect {
        if let button = statusItem.button, let window = button.window {
            let rectInWindow = button.convert(button.bounds, to: nil)
            return window.convertToScreen(rectInWindow)
        }
        let screen = NSScreen.main?.frame ?? .zero
        return NSRect(x: screen.midX, y: screen.maxY - 24, width: 0, height: 0)
    }

    private func anchorScreen() -> NSScreen? {
        let anchor = statusItemAnchor()
        let point = NSPoint(x: anchor.midX, y: anchor.midY)
        if let screen = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) }) {
            return screen
        }
        return NSScreen.main ?? NSScreen.screens.first
    }
}
