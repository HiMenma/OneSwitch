import Foundation
import Carbon.HIToolbox

final class HotKeyCenter {
    private var handlerRef: EventHandlerRef?
    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
    private var idToSwitch: [UInt32: SwitchID] = [:]
    private var currentCombos: [SwitchID: KeyCombo] = [:]
    private var suspended = false

    var onTrigger: ((SwitchID) -> Void)?

    private static let signature: OSType = 0x4F535748 // 'OSWH'
    /// Localization key returned for combos the system refused to register.
    static let conflictErrorKey = "shortcut.conflict"

    init() {
        installHandler()
    }

    deinit {
        unregisterAll()
        if let handlerRef {
            RemoveEventHandler(handlerRef)
        }
    }

    private func installHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr else { return status }
            let center = Unmanaged<HotKeyCenter>.fromOpaque(userData).takeUnretainedValue()
            let index = hotKeyID.id
            DispatchQueue.main.async {
                if let id = center.idToSwitch[index] {
                    center.onTrigger?(id)
                }
            }
            return noErr
        }
        InstallEventHandler(GetApplicationEventTarget(), callback, 1, &eventType, userData, &handlerRef)
    }

    /// Replaces all registered global hotkeys. Returns per-switch localization
    /// keys for combos the system refused to register (usually because another
    /// app owns them).
    @discardableResult
    func reload(_ combos: [SwitchID: KeyCombo]) -> [SwitchID: String] {
        currentCombos = combos
        if suspended { return [:] }
        return applyCurrentCombos()
    }

    func setSuspended(_ value: Bool) {
        suspended = value
        if value {
            unregisterAll()
        } else {
            _ = applyCurrentCombos()
        }
    }

    private func applyCurrentCombos() -> [SwitchID: String] {
        unregisterAll()
        var errors: [SwitchID: String] = [:]
        for (id, combo) in currentCombos {
            guard let index = SwitchID.allCases.firstIndex(of: id) else { continue }
            let hotKeyID = UInt32(index + 1)
            let eventID = EventHotKeyID(signature: Self.signature, id: hotKeyID)
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(
                UInt32(combo.keyCode),
                combo.carbonModifiers,
                eventID,
                GetApplicationEventTarget(),
                0,
                &ref
            )
            if status == noErr, let ref {
                hotKeyRefs[hotKeyID] = ref
                idToSwitch[hotKeyID] = id
            } else {
                errors[id] = Self.conflictErrorKey
            }
        }
        return errors
    }

    private func unregisterAll() {
        for (_, ref) in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        idToSwitch.removeAll()
    }
}
