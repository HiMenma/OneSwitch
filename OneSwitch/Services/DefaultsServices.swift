import Foundation

/// Toggle backed by a `defaults` domain. `entries` maps each key to the value it
/// should hold while the switch is ON. The first entry is the primary read key.
final class DefaultsToggleService: SwitchService {
    struct Entry {
        let key: String
        let valueWhenOn: Bool
    }

    private let domain: String
    private let entries: [Entry]
    private let defaultValue: Bool
    private let processToRestart: String?
    private let onSubtitleKey: String
    private let offSubtitleKey: String

    init(
        domain: String,
        entries: [Entry],
        defaultValue: Bool,
        processToRestart: String?,
        onSubtitleKey: String,
        offSubtitleKey: String
    ) {
        self.domain = domain
        self.entries = entries
        self.defaultValue = defaultValue
        self.processToRestart = processToRestart
        self.onSubtitleKey = onSubtitleKey
        self.offSubtitleKey = offSubtitleKey
    }

    private func readIsOn() -> Bool {
        guard let primary = entries.first else { return false }
        let stored = Prefs.readBool(domain: domain, key: primary.key, defaultValue: defaultValue)
        return stored == primary.valueWhenOn
    }

    func snapshot() async -> SwitchSnapshot {
        let on = readIsOn()
        return SwitchSnapshot(phase: on ? .on : .off, subtitle: L10n.t(on ? onSubtitleKey : offSubtitleKey))
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        for entry in entries {
            let value = on ? entry.valueWhenOn : !entry.valueWhenOn
            try await Prefs.writeBool(domain: domain, key: entry.key, value: value)
        }
        if let processToRestart {
            _ = await Shell.run("/usr/bin/killall", [processToRestart], timeout: 5)
        }
        return await snapshot()
    }
}
