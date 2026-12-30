import SwiftUI

// MARK: - Switch identity

enum SwitchID: String, CaseIterable, Codable, Identifiable, Hashable {
    case hideDesktopIcons
    case darkMode
    case keepAwake
    case screenSaver
    case airpods
    case focus
    case nightShift
    case trueTone
    case lowPowerMode
    case hideDock
    case hideWidgets
    case muteMicrophone
    case lockKeyboard
    case lockScreen
    case showHiddenFiles
    case cleanScreen
    case presentationMode
    case screenResolution

    var id: String { rawValue }
}

enum SwitchKind {
    case toggle
    case action
    case picker
}

struct SwitchDefinition: Identifiable {
    let id: SwitchID
    let titleKey: String
    let symbol: String
    let kind: SwitchKind
    /// Some operations can surface a system permission or authorization dialog.
    let mayPrompt: Bool
    let initialSubtitleKey: String
    let detailKey: String

    /// Resolved on every access so the catalog follows runtime language changes.
    var title: String { L10n.t(titleKey) }
    var initialSubtitle: String { L10n.t(initialSubtitleKey) }
    var detail: String { L10n.t(detailKey) }
}

enum SwitchCatalog {
    static let defaultOrder: [SwitchID] = [
        .hideDesktopIcons, .darkMode, .keepAwake, .screenSaver, .airpods, .focus,
        .nightShift, .trueTone, .lowPowerMode, .hideDock, .hideWidgets, .muteMicrophone,
        .lockKeyboard, .lockScreen, .showHiddenFiles, .cleanScreen, .presentationMode, .screenResolution
    ]

    static let all: [SwitchDefinition] = [
        SwitchDefinition(
            id: .hideDesktopIcons, titleKey: "switch.hideDesktopIcons.title", symbol: "desktopcomputer", kind: .toggle, mayPrompt: false,
            initialSubtitleKey: "desktopIcons.subtitle.off",
            detailKey: "switch.hideDesktopIcons.detail"
        ),
        SwitchDefinition(
            id: .darkMode, titleKey: "switch.darkMode.title", symbol: "moon.fill", kind: .toggle, mayPrompt: true,
            initialSubtitleKey: "darkMode.subtitle.off",
            detailKey: "switch.darkMode.detail"
        ),
        SwitchDefinition(
            id: .keepAwake, titleKey: "switch.keepAwake.title", symbol: "cup.and.saucer.fill", kind: .toggle, mayPrompt: false,
            initialSubtitleKey: "keepAwake.subtitle.off",
            detailKey: "switch.keepAwake.detail"
        ),
        SwitchDefinition(
            id: .screenSaver, titleKey: "switch.screenSaver.title", symbol: "play.rectangle.fill", kind: .action, mayPrompt: false,
            initialSubtitleKey: "screenSaver.subtitle",
            detailKey: "switch.screenSaver.detail"
        ),
        SwitchDefinition(
            id: .airpods, titleKey: "switch.airpods.title", symbol: "headphones", kind: .toggle, mayPrompt: true,
            initialSubtitleKey: "airpods.subtitle.connect",
            detailKey: "switch.airpods.detail"
        ),
        SwitchDefinition(
            id: .focus, titleKey: "switch.focus.title", symbol: "moon.zzz.fill", kind: .toggle, mayPrompt: true,
            initialSubtitleKey: "focus.subtitle.idle",
            detailKey: "switch.focus.detail"
        ),
        SwitchDefinition(
            id: .nightShift, titleKey: "switch.nightShift.title", symbol: "sunset.fill", kind: .toggle, mayPrompt: false,
            initialSubtitleKey: "nightShift.subtitle.off",
            detailKey: "switch.nightShift.detail"
        ),
        SwitchDefinition(
            id: .trueTone, titleKey: "switch.trueTone.title", symbol: "sun.max.fill", kind: .toggle, mayPrompt: false,
            initialSubtitleKey: "trueTone.subtitle.off",
            detailKey: "switch.trueTone.detail"
        ),
        SwitchDefinition(
            id: .lowPowerMode, titleKey: "switch.lowPowerMode.title", symbol: "battery.50percent", kind: .toggle, mayPrompt: true,
            initialSubtitleKey: "lowPowerMode.subtitle.off",
            detailKey: "switch.lowPowerMode.detail"
        ),
        SwitchDefinition(
            id: .hideDock, titleKey: "switch.hideDock.title", symbol: "dock.rectangle", kind: .toggle, mayPrompt: false,
            initialSubtitleKey: "dock.subtitle.off",
            detailKey: "switch.hideDock.detail"
        ),
        SwitchDefinition(
            id: .hideWidgets, titleKey: "switch.hideWidgets.title", symbol: "square.grid.2x2.fill", kind: .toggle, mayPrompt: false,
            initialSubtitleKey: "widgets.subtitle.off",
            detailKey: "switch.hideWidgets.detail"
        ),
        SwitchDefinition(
            id: .muteMicrophone, titleKey: "switch.muteMicrophone.title", symbol: "mic.slash.fill", kind: .toggle, mayPrompt: false,
            initialSubtitleKey: "mic.subtitle.off",
            detailKey: "switch.muteMicrophone.detail"
        ),
        SwitchDefinition(
            id: .lockKeyboard, titleKey: "switch.lockKeyboard.title", symbol: "keyboard.fill", kind: .toggle, mayPrompt: true,
            initialSubtitleKey: "keyboard.subtitle.unlocked",
            detailKey: "switch.lockKeyboard.detail"
        ),
        SwitchDefinition(
            id: .lockScreen, titleKey: "switch.lockScreen.title", symbol: "lock.fill", kind: .action, mayPrompt: false,
            initialSubtitleKey: "lockScreen.subtitle",
            detailKey: "switch.lockScreen.detail"
        ),
        SwitchDefinition(
            id: .showHiddenFiles, titleKey: "switch.showHiddenFiles.title", symbol: "eye.fill", kind: .toggle, mayPrompt: false,
            initialSubtitleKey: "hiddenFiles.subtitle.off",
            detailKey: "switch.showHiddenFiles.detail"
        ),
        SwitchDefinition(
            id: .cleanScreen, titleKey: "switch.cleanScreen.title", symbol: "sparkles", kind: .action, mayPrompt: false,
            initialSubtitleKey: "cleanScreen.subtitle.idle",
            detailKey: "switch.cleanScreen.detail"
        ),
        SwitchDefinition(
            id: .presentationMode, titleKey: "switch.presentationMode.title", symbol: "rectangle.on.rectangle.fill", kind: .toggle, mayPrompt: false,
            initialSubtitleKey: "presentation.subtitle.off",
            detailKey: "switch.presentationMode.detail"
        ),
        SwitchDefinition(
            id: .screenResolution, titleKey: "switch.screenResolution.title", symbol: "arrow.up.left.and.arrow.down.right", kind: .picker, mayPrompt: false,
            initialSubtitleKey: "resolution.subtitle.initial",
            detailKey: "switch.screenResolution.detail"
        )
    ]

    private static let byID: [SwitchID: SwitchDefinition] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    static func definition(for id: SwitchID) -> SwitchDefinition {
        byID[id] ?? all[0]
    }
}

// MARK: - Runtime state

struct SwitchSnapshot: Equatable {
    enum Phase: Equatable {
        case on
        case off
    }

    var phase: Phase = .off
    var subtitle: String
    var isBusy: Bool = false
    var isUnavailable: Bool = false
    /// Momentary actions (screen saver, lock screen) briefly show a success state.
    var transientSuccess: Bool = false

    var isOn: Bool { phase == .on }

    static func unavailable(_ subtitle: String) -> SwitchSnapshot {
        SwitchSnapshot(phase: .off, subtitle: subtitle, isUnavailable: true)
    }
}

struct SwitchError: LocalizedError {
    let message: String
    let permissionURL: URL?

    init(_ message: String, permissionURL: URL? = nil) {
        self.message = message
        self.permissionURL = permissionURL
    }

    var errorDescription: String? { message }
}

enum PermissionLinks {
    static let automation = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!
    static let accessibility = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
    static let bluetooth = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth")!
    static let loginItems = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!
}
