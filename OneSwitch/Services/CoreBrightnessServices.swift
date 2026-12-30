import Foundation
import ObjectiveC.runtime
import Darwin

/// Small runtime bridge to CoreBrightness private clients. All selectors are
/// resolved dynamically, so a missing class or method disables the switch
/// instead of crashing the app.
enum CoreBrightnessBridge {
    private static let frameworkPath = "/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness"

    static func makeClient(_ className: String) -> AnyObject? {
        guard dlopen(frameworkPath, RTLD_NOW) != nil else { return nil }
        guard let cls = NSClassFromString(className) as? NSObject.Type else { return nil }
        return cls.init()
    }

    static func boolGetter(_ object: AnyObject, _ selectorName: String) -> Bool? {
        let selector = NSSelectorFromString(selectorName)
        guard let cls = object_getClass(object),
              let method = class_getInstanceMethod(cls, selector) else { return nil }
        typealias Function = @convention(c) (AnyObject, Selector) -> Bool
        let function = unsafeBitCast(method_getImplementation(method), to: Function.self)
        return function(object, selector)
    }

    static func boolSetter(_ object: AnyObject, _ selectorName: String, _ value: Bool) -> Bool? {
        let selector = NSSelectorFromString(selectorName)
        guard let cls = object_getClass(object),
              let method = class_getInstanceMethod(cls, selector) else { return nil }
        typealias Function = @convention(c) (AnyObject, Selector, Bool) -> Bool
        let function = unsafeBitCast(method_getImplementation(method), to: Function.self)
        return function(object, selector, value)
    }

    /// `getBlueLightStatus:` fills a C struct whose first byte is the enabled flag.
    static func blueLightEnabled(_ object: AnyObject) -> Bool? {
        let selector = NSSelectorFromString("getBlueLightStatus:")
        guard let cls = object_getClass(object),
              let method = class_getInstanceMethod(cls, selector) else { return nil }
        typealias Function = @convention(c) (AnyObject, Selector, UnsafeMutableRawPointer) -> Bool
        let function = unsafeBitCast(method_getImplementation(method), to: Function.self)
        var buffer = [UInt8](repeating: 0, count: 64)
        let ok = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let base = raw.baseAddress else { return false }
            return function(object, selector, base)
        }
        guard ok, buffer.count > 1 else { return nil }
        // BlueLightStatus { BOOL enabled; BOOL active; BOOL sunSchedulePermitted; ... }
        // `active` reflects whether Night Shift is currently applied; `enabled`
        // stays true even after setEnabled(false) on recent macOS versions.
        return buffer[1] != 0
    }
}

@MainActor
final class NightShiftService: SwitchService {
    private var client: AnyObject?
    private var clientChecked = false

    private func getClient() -> AnyObject? {
        if clientChecked { return client }
        clientChecked = true
        client = CoreBrightnessBridge.makeClient("CBBlueLightClient")
        return client
    }

    private func readLocked() -> SwitchSnapshot {
        guard let client = getClient() else {
            return .unavailable(L10n.t("nightShift.unavailable.noAPI"))
        }
        guard CoreBrightnessBridge.boolGetter(client, "supported") == true else {
            return .unavailable(L10n.t("nightShift.unavailable.display"))
        }
        let enabled = CoreBrightnessBridge.blueLightEnabled(client) ?? false
        return SwitchSnapshot(
            phase: enabled ? .on : .off,
            subtitle: L10n.t(enabled ? "nightShift.subtitle.on" : "nightShift.subtitle.off")
        )
    }

    func snapshot() async -> SwitchSnapshot {
        readLocked()
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        guard let client = getClient() else {
            throw SwitchError(L10n.t("nightShift.error.noAPI"))
        }
        guard CoreBrightnessBridge.boolGetter(client, "supported") == true else {
            throw SwitchError(L10n.t("nightShift.error.display"))
        }
        guard let accepted = CoreBrightnessBridge.boolSetter(client, "setEnabled:", on), accepted else {
            throw SwitchError(L10n.t("nightShift.error.rejected"))
        }
        try? await Task.sleep(nanoseconds: 160_000_000)
        let now = CoreBrightnessBridge.blueLightEnabled(client) ?? !on
        guard now == on else {
            throw SwitchError(L10n.t("nightShift.error.unchanged"))
        }
        return SwitchSnapshot(
            phase: now ? .on : .off,
            subtitle: L10n.t(now ? "nightShift.subtitle.on" : "nightShift.subtitle.off")
        )
    }
}

@MainActor
final class TrueToneService: SwitchService {
    private var client: AnyObject?
    private var clientChecked = false

    private func getClient() -> AnyObject? {
        if clientChecked { return client }
        clientChecked = true
        client = CoreBrightnessBridge.makeClient("CBTrueToneClient")
        return client
    }

    private func readLocked() -> SwitchSnapshot {
        guard let client = getClient() else {
            return .unavailable(L10n.t("trueTone.unavailable.noAPI"))
        }
        let supported = CoreBrightnessBridge.boolGetter(client, "supported") ?? false
        let available = CoreBrightnessBridge.boolGetter(client, "available") ?? false
        guard supported, available else {
            return .unavailable(L10n.t("trueTone.unavailable.display"))
        }
        let enabled = CoreBrightnessBridge.boolGetter(client, "enabled") ?? false
        return SwitchSnapshot(
            phase: enabled ? .on : .off,
            subtitle: L10n.t(enabled ? "trueTone.subtitle.on" : "trueTone.subtitle.off")
        )
    }

    func snapshot() async -> SwitchSnapshot {
        readLocked()
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        guard let client = getClient() else {
            throw SwitchError(L10n.t("trueTone.error.noAPI"))
        }
        let supported = CoreBrightnessBridge.boolGetter(client, "supported") ?? false
        let available = CoreBrightnessBridge.boolGetter(client, "available") ?? false
        guard supported, available else {
            throw SwitchError(L10n.t("trueTone.error.display"))
        }
        guard let accepted = CoreBrightnessBridge.boolSetter(client, "setEnabled:", on), accepted else {
            throw SwitchError(L10n.t("trueTone.error.rejected"))
        }
        try? await Task.sleep(nanoseconds: 160_000_000)
        let now = CoreBrightnessBridge.boolGetter(client, "enabled") ?? !on
        guard now == on else {
            throw SwitchError(L10n.t("trueTone.error.unchanged"))
        }
        return SwitchSnapshot(
            phase: now ? .on : .off,
            subtitle: L10n.t(now ? "trueTone.subtitle.on" : "trueTone.subtitle.off")
        )
    }
}
