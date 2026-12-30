import SwiftUI
import Combine

enum PanelRoute: Equatable {
    case panel
    case settings
    case resolution
}

enum SettingsTab: String, CaseIterable, Identifiable {
    case switches
    case shortcuts
    case appearance
    case general
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .switches: return L10n.t("settings.tab.switches")
        case .shortcuts: return L10n.t("settings.tab.shortcuts")
        case .appearance: return L10n.t("settings.tab.appearance")
        case .general: return L10n.t("settings.tab.general")
        case .about: return L10n.t("settings.tab.about")
        }
    }
}

struct PanelAppearance: Codable, Equatable {
    enum GlassStyle: String, Codable, CaseIterable {
        case clear
        case tinted

        var title: String {
            switch self {
            case .clear: return L10n.t("appearance.style.clear")
            case .tinted: return L10n.t("appearance.style.tinted")
            }
        }
    }

    enum Tone: String, Codable, CaseIterable {
        case dark
        case light

        var title: String {
            switch self {
            case .dark: return L10n.t("appearance.tone.dark")
            case .light: return L10n.t("appearance.tone.light")
            }
        }
    }

    var style: GlassStyle = .tinted
    var tone: Tone = .dark
    var tintStrength: Double = 0.75
}

@MainActor
final class AppModel: ObservableObject {
    private enum Keys {
        static let order = "oneswitch.order"
        static let hidden = "oneswitch.hidden"
        static let shortcuts = "oneswitch.shortcuts"
        static let appearance = "oneswitch.appearance"
        static let language = "oneswitch.language"
        static let airpodsAddress = "airpodsAddress"
        static let focusShortcutName = "focusShortcutName"
        static let defaultFocusShortcut = "OneSwitch Focus"
    }

    @Published var route: PanelRoute = .panel
    @Published var settingsTab: SettingsTab = .switches
    @Published var isPanelVisible = false

    @Published var order: [SwitchID] {
        didSet { persistOrder() }
    }

    @Published var hidden: Set<SwitchID> {
        didSet { persistHidden() }
    }

    @Published var shortcuts: [SwitchID: KeyCombo] {
        didSet { persistShortcuts() }
    }

    @Published var appearance: PanelAppearance {
        didSet { persistAppearance() }
    }

    @Published private(set) var language: AppLanguage

    @Published var airpodsAddress: String {
        didSet { UserDefaults.standard.set(airpodsAddress, forKey: Keys.airpodsAddress) }
    }

    @Published var focusShortcutName: String {
        didSet { UserDefaults.standard.set(focusShortcutName, forKey: Keys.focusShortcutName) }
    }

    @Published var shortcutNoticeKey: String?

    /// Wiring provided by AppDelegate / PanelController.
    var onShortcutsChanged: (([SwitchID: KeyCombo]) -> [SwitchID: String])?
    var onRecordingChanged: ((Bool) -> Void)?
    var onLanguageChanged: ((AppLanguage) -> Void)?
    var dismissPanel: (() -> Void)?
    var openPanel: (() -> Void)?
    var onResolutionChanged: (() -> Void)?

    init() {
        let defaults = UserDefaults.standard

        let savedOrder = (defaults.array(forKey: Keys.order) as? [String])?
            .compactMap(SwitchID.init(rawValue:)) ?? []
        var mergedOrder = savedOrder.filter { SwitchCatalog.defaultOrder.contains($0) }
        for id in SwitchCatalog.defaultOrder where !mergedOrder.contains(id) {
            mergedOrder.append(id)
        }
        order = mergedOrder

        let savedHidden = (defaults.array(forKey: Keys.hidden) as? [String])?
            .compactMap(SwitchID.init(rawValue:)) ?? []
        hidden = Set(savedHidden)

        var loadedShortcuts: [SwitchID: KeyCombo] = [:]
        if let data = defaults.data(forKey: Keys.shortcuts),
           let decoded = try? JSONDecoder().decode([String: KeyCombo].self, from: data) {
            for (key, combo) in decoded {
                if let id = SwitchID(rawValue: key) { loadedShortcuts[id] = combo }
            }
        }
        shortcuts = loadedShortcuts

        if let data = defaults.data(forKey: Keys.appearance),
           let decoded = try? JSONDecoder().decode(PanelAppearance.self, from: data) {
            appearance = decoded
        } else {
            appearance = PanelAppearance()
        }

        let savedLanguage = defaults.string(forKey: Keys.language).flatMap(AppLanguage.init(rawValue:)) ?? .system
        language = savedLanguage
        L10n.setLanguage(savedLanguage)

        airpodsAddress = defaults.string(forKey: Keys.airpodsAddress) ?? ""
        let savedFocusName = defaults.string(forKey: Keys.focusShortcutName) ?? ""
        focusShortcutName = savedFocusName.isEmpty ? Keys.defaultFocusShortcut : savedFocusName
    }

    // MARK: - Language

    func setLanguage(_ newLanguage: AppLanguage) {
        guard language != newLanguage else { return }
        // Update the string bundle before publishing so views that re-render
        // from this change already read strings in the new language.
        L10n.setLanguage(newLanguage)
        language = newLanguage
        UserDefaults.standard.set(newLanguage.rawValue, forKey: Keys.language)
        onLanguageChanged?(newLanguage)
    }

    // MARK: - Navigation

    func openSettings(tab: SettingsTab? = nil) {
        if let tab { settingsTab = tab }
        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
            route = .settings
        }
    }

    func backToPanel() {
        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
            route = .panel
        }
    }

    func openResolutionPicker() {
        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
            route = .resolution
        }
    }

    func closeResolutionPicker() {
        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
            route = .panel
        }
    }

    // MARK: - Switch layout

    func visibleSwitches() -> [SwitchID] {
        order.filter { !hidden.contains($0) }
    }

    func toggleVisibility(_ id: SwitchID) {
        var next = hidden
        if next.contains(id) {
            next.remove(id)
        } else {
            next.insert(id)
        }
        hidden = next
    }

    func move(_ id: SwitchID, by offset: Int) {
        guard let index = order.firstIndex(of: id) else { return }
        let target = index + offset
        guard order.indices.contains(target) else { return }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            order.swapAt(index, target)
        }
    }

    func showAllSwitches() {
        hidden = []
    }

    // MARK: - Shortcuts

    func setShortcut(_ combo: KeyCombo?, for id: SwitchID) {
        var next = shortcuts
        if let combo {
            for (other, existing) in next where other != id && existing == combo {
                next[other] = nil
            }
        }
        let previous = shortcuts
        next[id] = combo
        shortcuts = next

        if let apply = onShortcutsChanged {
            let errors = apply(shortcuts)
            if let messageKey = errors[id] {
                shortcuts = previous
                _ = apply(shortcuts)
                shortcutNoticeKey = messageKey
                return
            }
        }
        shortcutNoticeKey = nil
    }

    func beginShortcutRecording() {
        onRecordingChanged?(true)
    }

    func endShortcutRecording() {
        onRecordingChanged?(false)
    }

    // MARK: - Appearance

    func resetAppearance() {
        withAnimation(.easeOut(duration: 0.2)) {
            appearance = PanelAppearance()
        }
    }

    // MARK: - Reset

    func resetAllSettings() {
        order = SwitchCatalog.defaultOrder
        hidden = []
        shortcuts = [:]
        appearance = PanelAppearance()
        airpodsAddress = ""
        focusShortcutName = Keys.defaultFocusShortcut
        shortcutNoticeKey = nil
        setLanguage(.system)
        _ = onShortcutsChanged?(shortcuts)
    }

    // MARK: - Persistence

    private func persistOrder() {
        UserDefaults.standard.set(order.map(\.rawValue), forKey: Keys.order)
    }

    private func persistHidden() {
        UserDefaults.standard.set(hidden.map(\.rawValue), forKey: Keys.hidden)
    }

    private func persistShortcuts() {
        let encoded = Dictionary(uniqueKeysWithValues: shortcuts.map { ($0.key.rawValue, $0.value) })
        if let data = try? JSONEncoder().encode(encoded) {
            UserDefaults.standard.set(data, forKey: Keys.shortcuts)
        }
    }

    private func persistAppearance() {
        if let data = try? JSONEncoder().encode(appearance) {
            UserDefaults.standard.set(data, forKey: Keys.appearance)
        }
    }
}
