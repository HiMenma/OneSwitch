import Foundation
import AppKit
import SwiftUI
import ApplicationServices

// MARK: - Clean Screen

final class CleanScreenWindow: NSWindow {
    var onExit: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func keyDown(with event: NSEvent) {
        onExit?()
    }

    override func mouseDown(with event: NSEvent) {
        onExit?()
    }

    override func rightMouseDown(with event: NSEvent) {
        onExit?()
    }

    override func otherMouseDown(with event: NSEvent) {
        onExit?()
    }
}

@MainActor
final class CleanScreenService: SwitchService {
    private var windows: [CleanScreenWindow] = []
    private var resignObserver: NSObjectProtocol?
    private(set) var isActive = false
    var onStateChange: (() -> Void)?

    func snapshot() async -> SwitchSnapshot {
        SwitchSnapshot(
            phase: isActive ? .on : .off,
            subtitle: L10n.t(isActive ? "cleanScreen.subtitle.active" : "cleanScreen.subtitle.idle")
        )
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        if on {
            present()
        } else {
            dismiss()
        }
        return await snapshot()
    }

    func present() {
        guard !isActive else { return }
        guard !NSScreen.screens.isEmpty else { return }
        isActive = true

        NSApp.activate(ignoringOtherApps: true)

        for (index, screen) in NSScreen.screens.enumerated() {
            let window = CleanScreenWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.level = .screenSaver
            window.isOpaque = true
            window.backgroundColor = .black
            window.hasShadow = false
            window.isReleasedWhenClosed = false
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.setFrame(screen.frame, display: true)
            window.onExit = { [weak self] in
                DispatchQueue.main.async { self?.dismiss() }
            }

            let hint = NSTextField(labelWithString: L10n.t("cleanScreen.hint"))
            hint.font = NSFont.systemFont(ofSize: 13, weight: .medium)
            hint.textColor = NSColor.white.withAlphaComponent(0.32)
            hint.alignment = .center
            hint.drawsBackground = false
            hint.isBordered = false
            hint.isEditable = false
            hint.isSelectable = false
            hint.frame = NSRect(x: 0, y: 64, width: screen.frame.width, height: 22)
            hint.autoresizingMask = [.width]

            let container = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
            container.wantsLayer = true
            container.layer?.backgroundColor = NSColor.black.cgColor
            container.addSubview(hint)
            window.contentView = container

            windows.append(window)
            if index == 0 {
                window.makeKeyAndOrderFront(nil)
            } else {
                window.orderFrontRegardless()
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { [weak hint] in
                guard let hint else { return }
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.8
                    hint.animator().alphaValue = 0
                }
            }
        }

        NSCursor.hide()
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.dismiss()
            }
        }
    }

    func dismiss() {
        guard isActive else { return }
        isActive = false
        if let resignObserver {
            NotificationCenter.default.removeObserver(resignObserver)
            self.resignObserver = nil
        }
        for window in windows {
            window.onExit = nil
            window.orderOut(nil)
            window.close()
        }
        windows.removeAll()
        NSCursor.unhide()
        onStateChange?()
    }
}

// MARK: - Lock Keyboard

@MainActor
final class LockKeyboardService: SwitchService {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var hudPanel: NSPanel?
    private(set) var isLocked = false
    var onStateChange: (() -> Void)?

    func snapshot() async -> SwitchSnapshot {
        SwitchSnapshot(
            phase: isLocked ? .on : .off,
            subtitle: L10n.t(isLocked ? "keyboard.subtitle.locked" : "keyboard.subtitle.unlocked")
        )
    }

    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot {
        if on {
            try startLock()
        } else {
            stopLock()
        }
        return await snapshot()
    }

    private func startLock() throws {
        guard !isLocked else { return }

        guard AXIsProcessTrusted() else {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
            throw SwitchError(
                L10n.t("keyboard.error.permission"),
                permissionURL: PermissionLinks.accessibility
            )
        }

        let mask: CGEventMask = (CGEventMask(1) << CGEventType.keyDown.rawValue)
            | (CGEventMask(1) << CGEventType.keyUp.rawValue)
            | (CGEventMask(1) << CGEventType.flagsChanged.rawValue)

        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let service = Unmanaged<LockKeyboardService>.fromOpaque(refcon).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let eventTap = service.eventTap {
                    CGEvent.tapEnable(tap: eventTap, enable: true)
                }
                return Unmanaged.passUnretained(event)
            }
            // Swallow every key down / key up / modifier change. Mouse events are untouched.
            return nil
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            throw SwitchError(
                L10n.t("keyboard.error.tap"),
                permissionURL: PermissionLinks.accessibility
            )
        }

        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            throw SwitchError(L10n.t("keyboard.error.runLoop"))
        }

        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        eventTap = tap
        runLoopSource = source
        isLocked = true
        showHUD()
    }

    private func stopLock() {
        guard isLocked || eventTap != nil else {
            hideHUD()
            return
        }
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        isLocked = false
        hideHUD()
    }

    func stop() {
        stopLock()
    }

    /// Rebuilds the floating HUD so its text follows a language change.
    func refreshHUD() {
        guard hudPanel != nil else { return }
        hideHUD()
        showHUD()
    }

    private func unlockFromHUD() {
        stopLock()
        onStateChange?()
    }

    private func showHUD() {
        guard hudPanel == nil else { return }
        let view = KeyboardLockHUDView(onUnlock: { [weak self] in
            self?.unlockFromHUD()
        })
        let hosting = NSHostingView(rootView: view)
        let size = NSSize(width: 262, height: 52)
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.isMovable = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting

        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let visible = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: visible.maxX - size.width - 16, y: visible.maxY - size.height - 10))
        }
        panel.orderFrontRegardless()
        hudPanel = panel
    }

    private func hideHUD() {
        hudPanel?.orderOut(nil)
        hudPanel = nil
    }
}

// MARK: - Lock keyboard HUD

struct KeyboardLockHUDView: View {
    let onUnlock: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "keyboard.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color(red: 1.0, green: 0.69, blue: 0.30))
            VStack(alignment: .leading, spacing: 1) {
                Text(L10n.t("keyboard.hud.title"))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.96))
                Text(L10n.t("keyboard.hud.subtitle"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.58))
            }
            Spacer(minLength: 8)
            Button(action: onUnlock) {
                Text(L10n.t("keyboard.hud.unlock"))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.white.opacity(0.96))
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background { HUDButtonBackground() }
                    .contentShape(Capsule(style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .frame(width: 262, height: 52)
        .background { HUDBackground() }
    }
}

private struct HUDBackground: View {
    var body: some View {
        if #available(macOS 26.0, *) {
            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.26, green: 0.19, blue: 0.12).opacity(0.80),
                            Color.black.opacity(0.86)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .glassEffect(.clear, in: Capsule(style: .continuous))
                .clipShape(Capsule(style: .continuous))
                .shadow(color: .black.opacity(0.34), radius: 16, y: 8)
        } else {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    Capsule(style: .continuous).fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.26, green: 0.19, blue: 0.12).opacity(0.74),
                                Color.black.opacity(0.82)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
                .overlay { Capsule(style: .continuous).strokeBorder(Color.white.opacity(0.20), lineWidth: 0.8) }
                .shadow(color: .black.opacity(0.30), radius: 14, y: 6)
        }
    }
}

private struct HUDButtonBackground: View {
    var body: some View {
        if #available(macOS 26.0, *) {
            Capsule(style: .continuous)
                .fill(Color.white.opacity(0.10))
                .glassEffect(.clear.interactive(), in: Capsule(style: .continuous))
        } else {
            Capsule(style: .continuous)
                .fill(Color.white.opacity(0.14))
                .overlay { Capsule(style: .continuous).strokeBorder(Color.white.opacity(0.24), lineWidth: 0.7) }
        }
    }
}
