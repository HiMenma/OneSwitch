import Foundation
import SwiftUI
import Combine

enum ToastStyle {
    case error
    case success
    case info
}

struct ToastMessage: Identifiable, Equatable {
    let id: UUID
    let text: String
    let style: ToastStyle
    let actionTitle: String?
    let actionURL: URL?

    init(text: String, style: ToastStyle, actionTitle: String? = nil, actionURL: URL? = nil) {
        self.id = UUID()
        self.text = text
        self.style = style
        self.actionTitle = actionTitle
        self.actionURL = actionURL
    }
}

@MainActor
final class SwitchManager: ObservableObject {
    @Published private(set) var snapshots: [SwitchID: SwitchSnapshot] = [:]
    @Published var toast: ToastMessage?
    @Published private(set) var isPrompting = false
    @Published private(set) var pairedAudioDevices: [BluetoothDeviceInfo] = []
    @Published private(set) var resolutionOptions: [DisplayModeOption] = []
    @Published private(set) var currentResolutionID: String?

    private let model: AppModel
    private var services: [SwitchID: SwitchService] = [:]
    private let resolutionService: ScreenResolutionService
    private let keepAwakeService: KeepAwakeService
    private let cleanScreenService: CleanScreenService
    private let lockKeyboardService: LockKeyboardService
    private let airPodsService: AirPodsService

    private var refreshTask: Task<Void, Never>?
    private var toastDismissWorkItem: DispatchWorkItem?
    private var transientTokens: [SwitchID: UUID] = [:]
    private var promptCount = 0

    var isAnyBusy: Bool {
        snapshots.values.contains { $0.isBusy }
    }

    var isCleanScreenActive: Bool {
        cleanScreenService.isActive
    }

    init(model: AppModel) {
        self.model = model

        let desktopIcons = DefaultsToggleService(
            domain: "com.apple.finder",
            entries: [.init(key: "CreateDesktop", valueWhenOn: false)],
            defaultValue: true,
            processToRestart: "Finder",
            onSubtitleKey: "desktopIcons.subtitle.on",
            offSubtitleKey: "desktopIcons.subtitle.off"
        )
        let dock = DefaultsToggleService(
            domain: "com.apple.dock",
            entries: [.init(key: "autohide", valueWhenOn: true)],
            defaultValue: false,
            processToRestart: "Dock",
            onSubtitleKey: "dock.subtitle.on",
            offSubtitleKey: "dock.subtitle.off"
        )
        let widgets = DefaultsToggleService(
            domain: "com.apple.WindowManager",
            entries: [
                .init(key: "StandardHideWidgets", valueWhenOn: true),
                .init(key: "StageManagerHideWidgets", valueWhenOn: true)
            ],
            defaultValue: false,
            processToRestart: "WindowManager",
            onSubtitleKey: "widgets.subtitle.on",
            offSubtitleKey: "widgets.subtitle.off"
        )
        let hiddenFiles = DefaultsToggleService(
            domain: "com.apple.finder",
            entries: [.init(key: "AppleShowAllFiles", valueWhenOn: true)],
            defaultValue: false,
            processToRestart: "Finder",
            onSubtitleKey: "hiddenFiles.subtitle.on",
            offSubtitleKey: "hiddenFiles.subtitle.off"
        )

        let keepAwake = KeepAwakeService()
        let cleanScreen = CleanScreenService()
        let lockKeyboard = LockKeyboardService()
        let airPods = AirPodsService()
        let resolution = ScreenResolutionService()

        keepAwakeService = keepAwake
        cleanScreenService = cleanScreen
        lockKeyboardService = lockKeyboard
        airPodsService = airPods
        resolutionService = resolution

        services = [
            .hideDesktopIcons: desktopIcons,
            .darkMode: DarkModeService(),
            .keepAwake: keepAwake,
            .screenSaver: ScreenSaverService(),
            .airpods: airPods,
            .focus: FocusService(),
            .nightShift: NightShiftService(),
            .trueTone: TrueToneService(),
            .lowPowerMode: LowPowerModeService(),
            .hideDock: dock,
            .hideWidgets: widgets,
            .muteMicrophone: MicrophoneService(),
            .lockKeyboard: lockKeyboard,
            .lockScreen: LockScreenService(),
            .showHiddenFiles: hiddenFiles,
            .cleanScreen: cleanScreen,
            .presentationMode: PresentationService(desktopIcons: desktopIcons, widgets: widgets, keepAwake: keepAwake),
            .screenResolution: resolution
        ]

        for id in SwitchID.allCases {
            let definition = SwitchCatalog.definition(for: id)
            snapshots[id] = SwitchSnapshot(phase: .off, subtitle: definition.initialSubtitle)
        }

        cleanScreen.onStateChange = { [weak self] in
            Task { @MainActor in
                await self?.refresh(id: .cleanScreen)
            }
        }
        lockKeyboard.onStateChange = { [weak self] in
            Task { @MainActor in
                await self?.refresh(id: .lockKeyboard)
            }
        }

        // Snapshots cache display strings, so re-read every service when the
        // interface language changes. The callback fires synchronously from
        // AppModel.setLanguage before any toast shown by the caller.
        model.onLanguageChanged = { [weak self] _ in
            guard let self else { return }
            self.dismissToast()
            self.lockKeyboardService.refreshHUD()
            Task { @MainActor in
                await self.refreshAll()
            }
        }
    }

    func snapshot(for id: SwitchID) -> SwitchSnapshot {
        snapshots[id] ?? SwitchSnapshot(phase: .off, subtitle: SwitchCatalog.definition(for: id).initialSubtitle)
    }

    // MARK: - Refresh

    func startAutoRefresh() {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard let self, !Task.isCancelled else { break }
                if self.model.isPanelVisible {
                    await self.refreshAll()
                }
            }
        }
    }

    func refreshAll() async {
        for id in SwitchID.allCases {
            if snapshots[id]?.isBusy == true { continue }
            await refresh(id: id)
        }
        refreshResolutionOptions()
    }

    func refresh(id: SwitchID) async {
        guard let service = services[id] else { return }
        if snapshots[id]?.isBusy == true { return }
        let newSnapshot = await service.snapshot()
        if snapshots[id]?.isBusy == true { return }
        var merged = newSnapshot
        if snapshots[id]?.transientSuccess == true {
            merged.transientSuccess = true
        }
        snapshots[id] = merged
    }

    func refreshResolutionOptions() {
        let options = resolutionService.options()
        resolutionOptions = options
        currentResolutionID = resolutionService.currentOptionID()
    }

    // MARK: - Toggle

    func toggle(_ id: SwitchID) {
        Task { await performToggle(id) }
    }

    func triggerFromHotKey(_ id: SwitchID) {
        Task { await performToggle(id) }
    }

    func performToggle(_ id: SwitchID) async {
        let definition = SwitchCatalog.definition(for: id)

        if id == .screenResolution {
            if !model.isPanelVisible { model.openPanel?() }
            refreshResolutionOptions()
            model.openResolutionPicker()
            return
        }

        guard let service = services[id], var snap = snapshots[id] else { return }
        if snap.isBusy { return }
        if snap.isUnavailable {
            showToast(snap.subtitle, style: .error)
            return
        }

        let desired: Bool
        switch definition.kind {
        case .toggle, .action:
            desired = snap.phase != .on
        case .picker:
            desired = true
        }

        snap.isBusy = true
        snapshots[id] = snap

        let usesPrompt = definition.mayPrompt
        if usesPrompt { beginPrompt() }
        defer { if usesPrompt { endPrompt() } }

        do {
            var newSnapshot = try await service.set(desired)

            if definition.kind == .action && id != .cleanScreen {
                newSnapshot.phase = .off
                newSnapshot.transientSuccess = true
                newSnapshot.isBusy = false
                snapshots[id] = newSnapshot
                scheduleTransientReset(for: id)
            } else {
                newSnapshot.isBusy = false
                snapshots[id] = newSnapshot
            }

            if id == .screenResolution {
                refreshResolutionOptions()
            }

            if [.screenSaver, .lockScreen, .cleanScreen].contains(id) {
                model.dismissPanel?()
            }
        } catch {
            var failed = snapshots[id] ?? snap
            failed.isBusy = false
            snapshots[id] = failed

            let message: String
            if let localized = error as? LocalizedError, let description = localized.errorDescription {
                message = description
            } else {
                message = error.localizedDescription
            }
            let permissionURL = (error as? SwitchError)?.permissionURL
            showToast(
                message,
                style: .error,
                actionTitle: permissionURL == nil ? nil : L10n.t("common.openSettings"),
                actionURL: permissionURL
            )
            if !model.isPanelVisible {
                model.openPanel?()
            }
        }
    }

    func selectResolution(_ optionID: String) {
        Task {
            do {
                let snap = try await resolutionService.setResolution(optionID)
                snapshots[.screenResolution] = snap
                refreshResolutionOptions()
                model.onResolutionChanged?()
                let optionTitle = resolutionOptions.first(where: { $0.id == optionID })?.title
                let message = optionTitle.map { L10n.f("toast.resolutionSwitched", $0) } ?? snap.subtitle
                showToast(message, style: .success)
            } catch {
                let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                showToast(message, style: .error)
            }
        }
    }

    private func scheduleTransientReset(for id: SwitchID) {
        let token = UUID()
        transientTokens[id] = token
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard let self, self.transientTokens[id] == token else { return }
            if var snap = self.snapshots[id] {
                snap.transientSuccess = false
                snap.isBusy = false
                self.snapshots[id] = snap
            }
        }
    }

    // MARK: - Paired devices

    func reloadPairedDevices() {
        beginPrompt()
        Task { [weak self] in
            let devices = await Task.detached(priority: .userInitiated) {
                AirPodsService.listPairedAudioDevices()
            }.value
            guard let self else { return }
            self.pairedAudioDevices = devices
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            self.endPrompt()
        }
    }

    // MARK: - Prompt tracking

    private func beginPrompt() {
        promptCount += 1
        isPrompting = promptCount > 0
    }

    private func endPrompt() {
        promptCount = max(0, promptCount - 1)
        isPrompting = promptCount > 0
    }

    // MARK: - Toast

    func showToast(_ text: String, style: ToastStyle, actionTitle: String? = nil, actionURL: URL? = nil) {
        toastDismissWorkItem?.cancel()
        let message = ToastMessage(text: text, style: style, actionTitle: actionTitle, actionURL: actionURL)
        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            toast = message
        }
        let delay: TimeInterval = style == .error ? 9.0 : 3.2
        let item = DispatchWorkItem { [weak self] in
            guard let self, self.toast?.id == message.id else { return }
            self.dismissToast()
        }
        toastDismissWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    func dismissToast() {
        toastDismissWorkItem?.cancel()
        toastDismissWorkItem = nil
        withAnimation(.easeOut(duration: 0.18)) {
            toast = nil
        }
    }

    // MARK: - Shutdown

    func shutdown() {
        refreshTask?.cancel()
        toastDismissWorkItem?.cancel()
        keepAwakeService.release()
        lockKeyboardService.stop()
        cleanScreenService.dismiss()
    }
}
