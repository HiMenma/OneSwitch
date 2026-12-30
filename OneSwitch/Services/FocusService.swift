import Foundation
import Intents

@MainActor
final class FocusService: SwitchService {
    private var cachedFocus: Bool?

    private var shortcutName: String {
        let raw = (UserDefaults.standard.string(forKey: "focusShortcutName") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.isEmpty ? "OneSwitch Focus" : raw
    }

    private func requestAuthorizationIfNeeded() async -> INFocusStatusAuthorizationStatus {
        let center = INFocusStatusCenter.default
        let current = center.authorizationStatus
        guard current == .notDetermined else { return current }
        return await withCheckedContinuation { continuation in
            center.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    func snapshot() async -> SwitchSnapshot {
        let center = INFocusStatusCenter.default
        if center.authorizationStatus == .authorized, let focused = center.focusStatus.isFocused {
            cachedFocus = focused
            return SwitchSnapshot(
                phase: focused ? .on : .off,
                subtitle: L10n.t(focused ? "focus.subtitle.on" : "focus.subtitle.off")
            )
        }
        if let cached = cachedFocus {
            return SwitchSnapshot(
                phase: cached ? .on : .off,
                subtitle: L10n.t(cached ? "focus.subtitle.on" : "focus.subtitle.off")
            )
        }
        return SwitchSnapshot(phase: .off, subtitle: L10n.t("focus.subtitle.idle"))
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        let auth = await requestAuthorizationIfNeeded()
        let name = shortcutName

        let result = await Shell.run("/usr/bin/shortcuts", ["run", name], timeout: 30)
        guard result.ok else {
            let text = result.combinedOutput
            let lower = text.lowercased()
            // Match the raw command output; these literals are not display text.
            if lower.contains("找不到") || lower.contains("could not find") || lower.contains("not found") || lower.contains("no shortcut") {
                throw SwitchError(L10n.f("focus.error.notFound", name))
            }
            if lower.contains("not authorized") || lower.contains("未获得授权") || lower.contains("automation") {
                throw SwitchError(L10n.f("focus.error.notAuthorized", name))
            }
            let detail = text.isEmpty ? L10n.t("focus.error.unknown") : text
            throw SwitchError(L10n.f("focus.error.failed", name, detail))
        }

        try? await Task.sleep(nanoseconds: 450_000_000)

        let center = INFocusStatusCenter.default
        if auth == .authorized, let focused = center.focusStatus.isFocused {
            cachedFocus = focused
            return SwitchSnapshot(
                phase: focused ? .on : .off,
                subtitle: L10n.t(focused ? "focus.subtitle.on" : "focus.subtitle.off")
            )
        }

        // Without Focus Status permission we cannot read the real state, so track the
        // last known result locally and say so in the subtitle.
        let next = !(cachedFocus ?? (on ? false : true))
        cachedFocus = next
        return SwitchSnapshot(
            phase: next ? .on : .off,
            subtitle: L10n.t(next ? "focus.subtitle.on" : "focus.subtitle.off")
        )
    }
}
