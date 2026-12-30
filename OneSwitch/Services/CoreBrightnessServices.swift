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
            return .unavailable("系统不支持夜览控制")
        }
        guard CoreBrightnessBridge.boolGetter(client, "supported") == true else {
            return .unavailable("此显示器不支持夜览")
        }
        let enabled = CoreBrightnessBridge.blueLightEnabled(client) ?? false
        return SwitchSnapshot(phase: enabled ? .on : .off, subtitle: enabled ? "夜览已开启" : "夜览已关闭")
    }

    func snapshot() async -> SwitchSnapshot {
        readLocked()
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        guard let client = getClient() else {
            throw SwitchError("当前系统未提供夜览控制接口（CoreBrightness 私有 API 不可用）。")
        }
        guard CoreBrightnessBridge.boolGetter(client, "supported") == true else {
            throw SwitchError("此显示器不支持夜览。")
        }
        guard let accepted = CoreBrightnessBridge.boolSetter(client, "setEnabled:", on), accepted else {
            throw SwitchError("系统拒绝了夜览设置，可能被「显示器」设置或系统策略锁定。")
        }
        try? await Task.sleep(nanoseconds: 160_000_000)
        let now = CoreBrightnessBridge.blueLightEnabled(client) ?? !on
        guard now == on else {
            throw SwitchError("夜览状态没有改变，可能被系统设置锁定。")
        }
        return SwitchSnapshot(phase: now ? .on : .off, subtitle: now ? "夜览已开启" : "夜览已关闭")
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
            return .unavailable("系统不支持原彩显示控制")
        }
        let supported = CoreBrightnessBridge.boolGetter(client, "supported") ?? false
        let available = CoreBrightnessBridge.boolGetter(client, "available") ?? false
        guard supported, available else {
            return .unavailable("此显示器不支持原彩显示")
        }
        let enabled = CoreBrightnessBridge.boolGetter(client, "enabled") ?? false
        return SwitchSnapshot(phase: enabled ? .on : .off, subtitle: enabled ? "原彩显示已开启" : "原彩显示已关闭")
    }

    func snapshot() async -> SwitchSnapshot {
        readLocked()
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        guard let client = getClient() else {
            throw SwitchError("当前系统未提供原彩显示控制接口（CoreBrightness 私有 API 不可用）。")
        }
        let supported = CoreBrightnessBridge.boolGetter(client, "supported") ?? false
        let available = CoreBrightnessBridge.boolGetter(client, "available") ?? false
        guard supported, available else {
            throw SwitchError("此显示器不支持原彩显示。")
        }
        guard let accepted = CoreBrightnessBridge.boolSetter(client, "setEnabled:", on), accepted else {
            throw SwitchError("系统拒绝了原彩显示设置。")
        }
        try? await Task.sleep(nanoseconds: 160_000_000)
        let now = CoreBrightnessBridge.boolGetter(client, "enabled") ?? !on
        guard now == on else {
            throw SwitchError("原彩显示状态没有改变。")
        }
        return SwitchSnapshot(phase: now ? .on : .off, subtitle: now ? "原彩显示已开启" : "原彩显示已关闭")
    }
}
