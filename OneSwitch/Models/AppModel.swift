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
        case .switches: return "开关"
        case .shortcuts: return "快捷键"
        case .appearance: return "外观"
        case .general: return "通用"
        case .about: return "关于"
        }
    }
}

struct PanelAppearance: Codable, Equatable {
    enum GlassStyle: String, Codable, CaseIterable {
        case clear
        case tinted

        var title: String {
            switch self {
            case .clear: return "通透"
            case .tinted: return "着色"
            }
        }

        var englishTitle: String {
            switch self {
            case .clear: return "Clear"
            case .tinted: return "Tinted"
            }
        }
    }

    enum Tone: String, Codable, CaseIterable {
        case dark
        case light

        var title: String {
            switch self {
            case .dark: return "墨镜"
            case .light: return "雾面"
            }
        }

        var englishTitle: String {
            switch self {
            case .dark: return "Dark"
            case .light: return "Light"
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

    @Published var airpodsAddress: String {
        didSet { UserDefaults.standard.set(airpodsAddress, forKey: Keys.airpodsAddress) }
    }

    @Published var focusShortcutName: String {
        didSet { UserDefaults.standard.set(focusShortcutName, forKey: Keys.focusShortcutName) }
    }

    @Published var shortcutNotice: String?

    /// Wiring provided by AppDelegate / PanelController.
    var onShortcutsChanged: (([SwitchID: KeyCombo]) -> [SwitchID: String])?
    var onRecordingChanged: ((Bool) -> Void)?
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

        airpodsAddress = defaults.string(forKey: Keys.airpodsAddress) ?? ""
        let savedFocusName = defaults.string(forKey: Keys.focusShortcutName) ?? ""
        focusShortcutName = savedFocusName.isEmpty ? Keys.defaultFocusShortcut : savedFocusName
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
            if let message = errors[id] {
                shortcuts = previous
                _ = apply(shortcuts)
                shortcutNotice = message
                return
            }
        }
        shortcutNotice = nil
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
        shortcutNotice = nil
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
