import Foundation
import CoreGraphics

struct DisplayModeOption: Identifiable, Hashable {
    let id: String
    let width: Int
    let height: Int
    let pixelWidth: Int
    let pixelHeight: Int
    let refreshRate: Double

    var title: String { "\(width) × \(height)" }

    var detail: String {
        if pixelWidth > width {
            return "\(pixelWidth) × \(pixelHeight) · HiDPI"
        }
        return "\(pixelWidth) × \(pixelHeight)"
    }
}

@MainActor
final class ScreenResolutionService: SwitchService {
    private var modesByID: [String: CGDisplayMode] = [:]
    private var cachedOptions: [DisplayModeOption] = []
    private var cachedCurrentID: String?

    private var displayID: CGDirectDisplayID { CGMainDisplayID() }

    private func rebuildLocked() {
        modesByID.removeAll()
        cachedOptions.removeAll()
        cachedCurrentID = nil

        let options: [CFString: Any] = [kCGDisplayShowDuplicateLowResolutionModes: kCFBooleanTrue as Any]
        guard let modes = CGDisplayCopyAllDisplayModes(displayID, options as CFDictionary) as? [CGDisplayMode] else {
            return
        }

        var bestBySize: [String: CGDisplayMode] = [:]
        for mode in modes where mode.isUsableForDesktopGUI() {
            let id = "\(mode.width)x\(mode.height)"
            if let existing = bestBySize[id] {
                let existingHiDPI = existing.pixelWidth > existing.width
                let modeHiDPI = mode.pixelWidth > mode.width
                if modeHiDPI && !existingHiDPI {
                    bestBySize[id] = mode
                }
            } else {
                bestBySize[id] = mode
            }
        }

        let sorted = bestBySize.sorted { lhs, rhs in
            if lhs.value.width != rhs.value.width { return lhs.value.width < rhs.value.width }
            return lhs.value.height < rhs.value.height
        }

        for (id, mode) in sorted {
            modesByID[id] = mode
            cachedOptions.append(
                DisplayModeOption(
                    id: id,
                    width: mode.width,
                    height: mode.height,
                    pixelWidth: mode.pixelWidth,
                    pixelHeight: mode.pixelHeight,
                    refreshRate: mode.refreshRate
                )
            )
        }

        if let current = CGDisplayCopyDisplayMode(displayID) {
            let currentID = "\(current.width)x\(current.height)"
            if modesByID[currentID] != nil {
                cachedCurrentID = currentID
            } else if let fallback = cachedOptions.first(where: { $0.width == current.width && $0.height == current.height }) {
                cachedCurrentID = fallback.id
            }
        }
    }

    func options() -> [DisplayModeOption] {
        rebuildLocked()
        return cachedOptions
    }

    func currentOptionID() -> String? {
        if cachedOptions.isEmpty { rebuildLocked() }
        return cachedCurrentID
    }

    private func snapshotLocked() -> SwitchSnapshot {
        if cachedOptions.isEmpty { rebuildLocked() }
        guard let current = CGDisplayCopyDisplayMode(displayID) else {
            return .unavailable(L10n.t("resolution.unavailable.read"))
        }
        let sizeText = "\(current.width) × \(current.height)"
        if cachedOptions.count <= 1 {
            return SwitchSnapshot(
                phase: .off,
                subtitle: L10n.f("resolution.subtitle.single", sizeText),
                isUnavailable: true
            )
        }
        return SwitchSnapshot(phase: .off, subtitle: L10n.f("resolution.subtitle.current", sizeText))
    }

    func snapshot() async -> SwitchSnapshot {
        snapshotLocked()
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        await snapshot()
    }

    @discardableResult
    func setResolution(_ optionID: String) async throws -> SwitchSnapshot {
        if cachedOptions.isEmpty { rebuildLocked() }
        let mode = modesByID[optionID]
        let currentBefore = cachedCurrentID

        guard let mode else {
            throw SwitchError(L10n.t("resolution.error.notFound"))
        }
        guard optionID != currentBefore else {
            return await snapshot()
        }

        var configuration: CGDisplayConfigRef?
        let begin = CGBeginDisplayConfiguration(&configuration)
        guard begin == .success, let configuration else {
            throw SwitchError(L10n.f("resolution.error.begin", Int(begin.rawValue)))
        }
        let configured = CGConfigureDisplayWithDisplayMode(configuration, displayID, mode, nil)
        guard configured == .success else {
            CGCancelDisplayConfiguration(configuration)
            throw SwitchError(L10n.f("resolution.error.apply", Int(configured.rawValue)))
        }
        let completed = CGCompleteDisplayConfiguration(configuration, .forSession)
        guard completed == .success else {
            throw SwitchError(L10n.f("resolution.error.complete", Int(completed.rawValue)))
        }

        try? await Task.sleep(nanoseconds: 450_000_000)

        rebuildLocked()
        return snapshotLocked()
    }
}
