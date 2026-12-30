import SwiftUI
import AppKit

/// Owns the single active key-capture session so two recorders can never listen
/// at the same time. A mouse click outside the active recorder cancels capture.
final class ShortcutCaptureCenter {
    static let shared = ShortcutCaptureCenter()

    private var keyMonitor: Any?
    private var mouseMonitor: Any?
    private var ownerID: UUID?
    private var lastCancelledOwner: UUID?
    private var lastCancelTime: TimeInterval = 0

    private init() {}

    func start(owner: UUID, onKey: @escaping (NSEvent) -> Void, onCancel: @escaping () -> Void) {
        if let previousCancel = cancelHandler {
            previousCancel()
        }
        stop()
        ownerID = owner
        keyHandler = onKey
        cancelHandler = onCancel

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.ownerID == owner else { return event }
            self.keyHandler?(event)
            return nil
        }

        mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, self.ownerID == owner else { return event }
            self.lastCancelledOwner = owner
            self.lastCancelTime = Date.timeIntervalSinceReferenceDate
            let cancel = self.cancelHandler
            self.stop()
            cancel?()
            return event
        }
    }

    /// True when the click that just landed on this recorder was the same click
    /// that cancelled its capture; the button should ignore it instead of restarting.
    func consumeClickCancel(for owner: UUID) -> Bool {
        guard lastCancelledOwner == owner,
              Date.timeIntervalSinceReferenceDate - lastCancelTime < 0.35 else { return false }
        lastCancelledOwner = nil
        return true
    }

    func stop() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
        if let mouseMonitor {
            NSEvent.removeMonitor(mouseMonitor)
        }
        keyMonitor = nil
        mouseMonitor = nil
        ownerID = nil
        keyHandler = nil
        cancelHandler = nil
    }

    private var keyHandler: ((NSEvent) -> Void)?
    private var cancelHandler: (() -> Void)?
}

struct ShortcutRecorderButton: View {
    let combo: KeyCombo?
    let onCommit: (KeyCombo?) -> Void

    @EnvironmentObject private var model: AppModel
    @State private var recording = false
    @State private var ownerID = UUID()

    private var theme: Theme { Theme(appearance: model.appearance) }

    var body: some View {
        Button {
            if recording {
                stopRecording()
                return
            }
            if ShortcutCaptureCenter.shared.consumeClickCancel(for: ownerID) {
                return
            }
            startRecording()
        } label: {
            HStack(spacing: 5) {
                if recording {
                    Circle()
                        .fill(theme.accent)
                        .frame(width: 5, height: 5)
                }
                Text(recording ? L10n.t("shortcuts.recorder.recording") : (combo?.displayString ?? L10n.t("shortcuts.recorder.unset")))
                    .font(.system(size: 11.5, weight: .semibold, design: recording ? .default : .monospaced))
                    .foregroundStyle(recording ? theme.accent : (combo == nil ? theme.textSecondary : theme.textPrimary))
                    .lineLimit(1)
            }
            .frame(minWidth: 84)
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background {
                GlassSurface(shape: Capsule(style: .continuous), interactive: true, fill: theme.controlFill)
            }
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(PressScaleStyle(scale: 0.95))
        .onDisappear {
            if recording { stopRecording() }
        }
        .accessibilityLabel(
            L10n.f("shortcuts.recorder.accessibilityLabel", combo?.displayString ?? L10n.t("shortcuts.recorder.unset"))
        )
        .help(recording ? L10n.t("shortcuts.recorder.helpRecording") : L10n.t("shortcuts.recorder.helpIdle"))
    }

    private func startRecording() {
        ShortcutCaptureCenter.shared.start(
            owner: ownerID,
            onKey: { event in
                handleKey(event)
            },
            onCancel: {
                recording = false
                model.endShortcutRecording()
            }
        )
        model.beginShortcutRecording()
        recording = true
    }

    private func stopRecording() {
        ShortcutCaptureCenter.shared.stop()
        model.endShortcutRecording()
        recording = false
    }

    private func handleKey(_ event: NSEvent) {
        if event.keyCode == 53 { // Esc
            stopRecording()
            return
        }
        if event.keyCode == 51 || event.keyCode == 117 { // Delete / Forward Delete
            onCommit(nil)
            stopRecording()
            return
        }
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let isFunctionKey = KeyCombo.functionKeyCodes.contains(event.keyCode)
        guard !flags.isEmpty || isFunctionKey else {
            NSSound.beep()
            return
        }
        let newCombo = KeyCombo(keyCode: event.keyCode, flags: flags)
        onCommit(newCombo)
        stopRecording()
    }
}
