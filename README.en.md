# OneSwitch

[中文](README.md) | [English](README.en.md)

A macOS menu bar switch collection built from scratch with **SwiftUI + AppKit**, targeting **macOS 15 (Sequoia) and later**, with zero third-party UI dependencies.

The UI follows a Liquid Glass philosophy: **the entire panel is a single slab of glass, with titles, icons, and status text sitting beneath the glass; only interactive controls such as toggle knobs, buttons, and slider handles float above it**. No translucent outlined cards, dividers, or extra ornamentation — hierarchy is created through whitespace, alignment, and a restrained tea-colored tint.

> Independent implementation: the icons, panel, interactions, and copy are original work. No Fireball Studio trademarks, assets, or code are included, and this project is not affiliated with Fireball Studio.

<p align="center">
  <img src="docs/images/panel-en.webp" width="60%" alt="OneSwitch panel in English">
</p>

---

## Features

### 18 Switches

| Switch | System mechanism | Type | Permissions / limitations |
|---|---|---|---|
| Hide Desktop Icons | `defaults write com.apple.finder CreateDesktop` + restart Finder | Real system setting | No extra permission; Finder restarts briefly |
| Dark Mode | AppleScript controlling System Events `appearance preferences` | Real system appearance | Requires Automation permission on first use; prompts and offers a shortcut to System Settings on failure |
| Keep Awake | `IOPMAssertionCreateWithName`, preventing idle system sleep and display sleep | Real power assertion | No extra permission; automatically released when the app quits |
| Screen Saver | Launches `/System/Library/CoreServices/ScreenSaverEngine.app` | Real screen saver | No extra permission; action-style switch |
| Connect AirPods | `IOBluetoothDevice.pairedDevices()` / `openConnection()` / `closeConnection()`, switching default output via CoreAudio after connecting | Real Bluetooth connection | Requires Bluetooth permission on first use; device must be paired, powered on, and nearby. Connection depends on the headset's state; failures show a reason |
| Focus Mode | Runs a shortcut via `/usr/bin/shortcuts run <name>`; reads status with `INFocusStatusCenter` | Real Shortcuts + limited status read | Requires Focus Status authorization and a shortcut created in the Shortcuts app containing a "Set Focus" action; default name is `OneSwitch Focus`. Without read authorization, only the last local state is tracked |
| Night Shift | Dynamic invocation of `CBBlueLightClient` in `CoreBrightness.framework` | **Private API** | No extra permission; may break after system updates and auto-disables with a notice when unavailable. Status reads the `active` byte from `getBlueLightStatus:` |
| True Tone | Dynamic invocation of `CBTrueToneClient` in `CoreBrightness.framework` | **Private API** | Only available on supported displays; auto-disables with a notice otherwise |
| Low Power Mode | `pmset -a lowpowermode 0/1` elevated via `osascript ... with administrator privileges` | Real power policy | Prompts for an administrator password on every toggle; cancellation is reported; unsupported Macs auto-disable the switch |
| Auto-hide Dock | `defaults write com.apple.dock autohide` + restart Dock | Real system setting | No extra permission; Dock restarts briefly |
| Hide Widgets | `defaults write com.apple.WindowManager StandardHideWidgets` / `StageManagerHideWidgets` + restart WindowManager | Real system setting | No extra permission; window manager refreshes briefly |
| Mute Microphone | CoreAudio `kAudioDevicePropertyMute` on the default input device; falls back to zeroing `VolumeScalar` and remembering the previous volume | Real audio setting | No extra permission |
| Lock Keyboard | Intercepts `keyDown` / `keyUp` / `flagsChanged` via `CGEventTap`; shows a clickable unlock HUD in the top-right corner of the screen | Real event interception | Requires Accessibility permission; mouse remains usable. Shows an explanation and an "Open Settings" button when unauthorized |
| Lock Screen | Dynamic symbol `SACLockScreenImmediate` from `login.framework`; falls back to sending ⌃⌘Q via System Events on failure | **Private symbol** + fallback script | No extra permission (fallback requires Accessibility) |
| Show Hidden Files | `defaults write com.apple.finder AppleShowAllFiles` + restart Finder | Real system setting | No extra permission; Finder restarts briefly |
| Clean Screen | Creates a pure-black borderless window at `.screenSaver` level on every display; click anywhere or press Esc to exit, also exits on app switch | Real full-screen overlay | No extra permission; action-style switch |
| Presentation Mode | Composite switch: saves previous states → hides desktop icons, hides widgets, keeps awake; restores each item on disable | Real composite action | No extra permission; rolls back applied changes if activation fails partway |
| Screen Resolution | `CGDisplayCopyAllDisplayModes` + `CGBeginDisplayConfiguration` / `CGConfigureDisplayWithDisplayMode` / `CGCompleteDisplayConfiguration` | Real display mode switch | No extra permission; mirrored, remote, or virtual displays may expose only one mode |

### Menu Bar & Panel

- The persistent menu bar icon is a custom-drawn template image (rounded switch + knob) that automatically inverts with light/dark menu bar styles.
- Left-click toggles the glass panel; right-click opens a menu: `Open OneSwitch`, `Settings…`, `About OneSwitch`, `Quit OneSwitch`. The interface supports Simplified Chinese and English; switch instantly in Settings › General › Language without restarting.
- The panel and settings pages share the same glass slab: window size animates smoothly via `NSAnimationContext` when switching, while SwiftUI uses `glassEffectID("slab", in:)` (macOS 26+) or `matchedGeometryEffect` (macOS 15–25) to keep the same glass morphing continuously.
- Clicking outside the panel or pressing Esc closes it; outside-click dismissal is temporarily disabled while system permission dialogs are visible.
- All 18 switches are shown by default in a two-column grid, and panel height adjusts to the visible count. An empty state with an "Open Settings" button appears when all switches are hidden.

### Settings

- **Switches**: Reorder by dragging rows (`onDrag` / `onDrop`) or with up/down arrows; eye buttons control visibility in the panel; includes "Show All" and "Reset Default Order".
- **Shortcuts**: Record a global hotkey for each switch. Click the capsule and press a key combo; Esc cancels, Delete clears; at least one modifier key is required (F1–F20 may be used alone). Hotkeys are registered via Carbon `RegisterEventHotKey` and need no Accessibility permission. Conflicting combos preempt the other switch's binding; if a combo is taken by the system, the original binding is kept and a notice is shown. Registered hotkeys are temporarily suspended during recording to avoid accidental triggers.
- **Appearance**: Clear / Tinted, Dark (sunglasses) / Light (frosted), tint intensity slider, and reset to default appearance. All changes apply immediately and persist.
- **General**: Interface language (Follow System / 简体中文 / English, applied immediately), launch at login (`SMAppService.mainApp`), preferred headphone device (auto / specific paired audio device), Focus shortcut name, system permission statuses, and "Open Settings" links.
- **About**: Original app icon, version info, design notes, implementation notes, quit, and reset all settings.

### Launch at Login

Uses `SMAppService.mainApp.register()` / `unregister()`. **Move `OneSwitch.app` into the Applications folder before enabling it**; running directly from Xcode's DerivedData or `/tmp` usually returns `.notFound`, and the UI shows an explanation. If macOS requires approval, an "Open Login Items Settings" button is provided.

---

## System Permissions

| Permission | Used for | How it is triggered | Behavior when denied |
|---|---|---|---|
| Automation (System Events) | Dark Mode; Lock Screen fallback script | macOS prompt on first Dark Mode toggle | Toast at the bottom of the panel explains why and offers "Open Settings" |
| Accessibility | `CGEventTap` for Lock Keyboard; Lock Screen fallback | System prompt via `AXIsProcessTrustedWithOptions` on first click of "Lock Keyboard" | Toast with "Open Settings"; click the switch again after granting |
| Bluetooth | Finding and connecting paired AirPods / headphones | System prompt on first click of "Connect AirPods" or "Refresh Devices" | Toast with "Open Settings" |
| Focus Status | Reading current Focus Mode state | System prompt on first click of "Focus Mode" | Can still run the shortcut, but status reflects only the last local result |
| Administrator password | Low Power Mode (`pmset`) | macOS administrator authorization dialog on every toggle | Toast says cancelled when dismissed |

Switches that need no permission: Hide Desktop Icons, Keep Awake, Screen Saver, Night Shift, True Tone, Auto-hide Dock, Hide Widgets, Mute Microphone, Show Hidden Files, Clean Screen, Presentation Mode, Screen Resolution.

`Info.plist` (generated by Xcode build settings) includes:

- `LSUIElement = YES` (no Dock icon)
- `NSAppleEventsUsageDescription`
- `NSBluetoothAlwaysUsageDescription`
- `NSFocusStatusUsageDescription`

Usage descriptions, copyright, and display name are localized for Simplified Chinese and English via `Resources/InfoPlist.xcstrings`; UI strings live in `Resources/Localizable.xcstrings`.

App Sandbox is disabled (`ENABLE_APP_SANDBOX = NO`) because the app invokes `defaults`, `killall`, `osascript`, Bluetooth, and private frameworks. The project uses ad-hoc signing (`CODE_SIGN_IDENTITY = "-"`) and is not notarized.

---

## Build & Run

Requirements: macOS 15+, Xcode (built and verified with Xcode 27.3 / Swift 6.4 toolchain in Swift 5 language mode), no third-party dependencies.

### Prebuilt Packages (GitHub Actions)

`.github/workflows/build.yml` builds native `arm64` (Apple Silicon) and `x86_64` (Intel) packages separately:

- **Triggers**: Pushing a `v*` tag (e.g. `git tag v1.0.0 && git push origin v1.0.0`) builds and publishes to GitHub Releases automatically. You can also run it manually from the Actions tab (`workflow_dispatch`) and download the Artifacts from the run summary.
- **Asset names**: `OneSwitch-<version>-macOS-arm64.zip` and `OneSwitch-<version>-macOS-x86_64.zip`, each accompanied by a `.sha256` checksum file.
- **Architecture verification**: The pipeline runs `lipo` to confirm the binary contains only the target architecture before zipping.
- **First launch**: Pipeline builds are ad-hoc signed and not notarized, so downloads from a browser carry a quarantine attribute. After unzipping and moving to Applications, run once in Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/OneSwitch.app
```

Or choose "Open Anyway" under System Settings → Privacy & Security. To distribute with your own Developer ID, override `CODE_SIGN_IDENTITY` and `DEVELOPMENT_TEAM` in the workflow and add a notarization step.

### Xcode

```bash
open OneSwitch.xcodeproj
```

Select the `OneSwitch` scheme and run (⌘R). The app launches as a menu bar agent (`LSUIElement`) and does not appear in the Dock.

### Command Line

```bash
# Debug
xcodebuild -project OneSwitch.xcodeproj -scheme OneSwitch -configuration Debug \
  -derivedDataPath build build

open build/Build/Products/Debug/OneSwitch.app

# Release
xcodebuild -project OneSwitch.xcodeproj -scheme OneSwitch -configuration Release \
  -derivedDataPath build build
```

Or via Makefile:

```bash
make build      # Debug build
make release    # Release build
make run        # Build and launch Debug app
make icon       # Regenerate app icon PNGs (Scripts/make_icon.swift)
make clean
```

### Developer Preview Launch Flags

Flags for screenshots and debugging; normal usage is unaffected:

```bash
# Open the panel / settings tab / resolution picker directly (Debug & Release)
open -na build/Build/Products/Debug/OneSwitch.app --args --show-panel
open -na build/Build/Products/Debug/OneSwitch.app --args --show-settings switches
open -na build/Build/Products/Debug/OneSwitch.app --args --show-settings shortcuts
open -na build/Build/Products/Debug/OneSwitch.app --args --show-settings appearance
open -na build/Build/Products/Debug/OneSwitch.app --args --show-settings general
open -na build/Build/Products/Debug/OneSwitch.app --args --show-settings about
open -na build/Build/Products/Debug/OneSwitch.app --args --show-resolution

# Debug builds only: disable outside-click auto-close, shift panel horizontally, override appearance
--no-auto-close --panel-shift 180 --tone light --style clear --tint 0.75
```

Tab values after `--show-settings`: `switches` / `shortcuts` / `appearance` / `general` / `about`.

---

## Design Decisions

### 1. One Slab of Glass, Not a Stack of Glass Cards

- The panel itself is a single glass slab; switch cells have **no** card background, border, divider, or shadow. A very faint rounded highlight appears only on hover to confirm the click target.
- Only genuinely clickable/draggable controls float above the glass: settings button, toggle knobs, action buttons, shortcut capsules, slider handles, and the settings back button. All floating controls use `.glassEffect(.clear.interactive(), in:)` (macOS 26+) for the system's glass lens feedback when pressed.
- The slab itself uses `.glassEffect(.regular, in:)` layered with a tea-colored gradient: `regular` blurs the desktop background enough to keep text legible, while the tea gradient unifies color temperature and white-text contrast. If the slab also used `.clear`, background text from light webpages or wallpapers would bleed through and wash out the white labels, so `.clear.interactive()` is reserved for controls.

### 2. Sunglasses / Tea-Tinted Glass

- Default appearance is "Tinted + Dark (sunglasses) + 75% intensity": a deep tea gradient over `regular` glass preserves the glassy feel of wallpaper colors showing through while keeping white text readable on both dark and light backgrounds.
- "Clear" reduces tea tint and dimming to preserve refraction; "Light" (frosted) uses a pale tea-milk gradient with dark text; the slider fine-tunes further.
- The window's `NSAppearance` follows the "Dark / Light" override rather than the system theme, preventing light system mode from lightening the glass and ruining white-text contrast.

### 3. Continuous Corner Squircle

- The panel uses `RoundedRectangle(cornerRadius: 42, style: .continuous)` for continuous curvature (squircle feel), with concentric capsule/continuous-rounded inner controls.
- A pure parameterized superellipse (`n = 4.2`) was tried first, but its corners pinched inward so far that the top-left title and settings back button fell outside the glass shape. Continuous rounded corners keep all content inside the glass while preserving continuous curvature. The `Superellipse` shape remains in `DesignSystem.swift` for reference.

### 4. Typography & Color

- A single warm amber accent (around `#FFB04D`, darker `#C2660F` in light themes) marks "on" states, action feedback, and selection; icons do not each get a different hue, avoiding a rainbow look.
- All icons use filled SF Symbols; icons turn amber when on and stay neutral when off.
- Restrained type scale: panel title 25 Bold, settings title 21 Bold, body 13.5 Semibold, secondary text 11.5 / 10.5 Medium.
- Spacing follows a rhythm of 8pt related items, 18pt secondary groups, and 30–32pt major sections; settings pages use whitespace and headings instead of cards.

### 5. Motion

- Panel ↔ Settings: the same glass slab expands/contracts smoothly with the window size (0.36s custom easing) while content cross-fades; no stacked gradients, glows, or decorative particles.
- Toggle knob slide uses `.spring(response: 0.28, dampingFraction: 0.82)`; buttons scale slightly on press.
- Respects Reduce Motion: window resize and press-scale animations are disabled when the system setting is on.
- Action-style switches (Screen Saver, Lock Screen) briefly show an amber checkmark before resetting; Clean Screen stays on while its overlay is active.

### 6. Fallback on macOS 15–25

- On macOS 15–25, `PanelSlab` uses `NSVisualEffectView(.hudWindow, .behindWindow)` + gradient + subtle edge highlight + shadow, keeping the same continuous corner radius, spacing, typography, and colors.
- Controls fall back to `.ultraThinMaterial` fill + gradient stroke.
- Note: the build environment for this verification was macOS 26 (Darwin 27.3 kernel); the macOS 15–25 fallback compiles and passes availability checks, but has not had a visual regression pass on a physical macOS 15 machine.

---

## Project Structure

```text
OneSwitch.xcodeproj/           Hand-written Xcode project (file-system synchronized groups)
OneSwitch/
  App/
    OneSwitchApp.swift         @main SwiftUI App + NSApplicationDelegateAdaptor
    AppDelegate.swift          Startup, dependency wiring, debug launch flags
    PanelController.swift      NSStatusItem, transparent borderless NSPanel, positioning, expand animation, context menu
    MenuBarIcon.swift          Custom-drawn template menu bar icon
    DebugLog.swift             Debug logging (no-op in Release)
  Models/
    SwitchModels.swift         SwitchID, SwitchCatalog (titles/icons/descriptions), snapshot models
    AppModel.swift             Routing, ordering, visibility, hotkeys, appearance, language, persistence
    KeyCombo.swift             Key codes / modifiers, Carbon mapping, display names
  Support/
    Localization.swift         AppLanguage, lproj bundle resolution, L10n dynamic lookups
  Services/
    SwitchService.swift        Service protocol
    SwitchManager.swift        State refresh (3s polling while panel visible), toggling, toasts, concurrency guard
    DefaultsServices.swift     Generic defaults + killall switches
    AppearancePowerServices.swift Dark Mode, Keep Awake, Screen Saver, Low Power Mode, Lock Screen, Presentation Mode
    CoreBrightnessServices.swift  Night Shift / True Tone dynamic invocation bridge
    BluetoothServices.swift    AirPods / headphone connection and audio output routing
    AudioServices.swift        CoreAudio input mute and device helpers
    FocusService.swift         Shortcuts + Focus Status
    DisplayServices.swift      Display mode enumeration and switching
    InputLockServices.swift    Clean Screen overlay, keyboard event tap, unlock HUD
    HotKeyCenter.swift         Carbon global hotkeys
    SystemSupport.swift        Launch at login, permission statuses
    Shell.swift                Subprocess wrapper, defaults read/write, error mapping
  UI/
    DesignSystem.swift         Theme, Metrics, Squircle, GlassSurface, GlassToggle, etc.
    PanelRootView.swift        Root view, glass slab, route switching, toast overlay
    PanelView.swift            Panel header, two-column switch grid, empty state, footer
    SwitchCell.swift           Cell (whole cell tappable, no nested buttons)
    ToastView.swift            Error / success toasts
    ResolutionPickerView.swift Resolution picker page
    SettingsView.swift         Settings shell, tabs, groups, segmented controls, sliders
    SwitchesSettingsView.swift Show/hide and reordering
    ShortcutRecorderButton.swift Shortcut recording and global capture center
    ShortcutsSettingsView.swift Shortcut list
    AppearanceSettingsView.swift Appearance settings
    GeneralSettingsView.swift  Launch at login, headphones, Focus, permissions
    AboutSettingsView.swift    About page
  Resources/Assets.xcassets/   AppIcon (custom PNGs), AccentColor
  Resources/Localizable.xcstrings  String Catalog (en / zh-Hans)
  Resources/InfoPlist.xcstrings    InfoPlist localization (usage descriptions, copyright, display name)
Scripts/make_icon.swift       Generates original 16–1024 px icons with CoreGraphics
Makefile / README.md / README.en.md
```

### State Synchronization

- All switch states refresh every 3 seconds while the panel is open; after toggling a switch, the UI immediately updates from the snapshot returned by the service.
- Switches currently mid-toggle are skipped by polling overwrites; external changes (e.g. changing Night Shift in System Settings) sync on the next refresh.
- Action-style switches (Screen Saver, Lock Screen) show a 1.6s success state on completion; Clean Screen and Lock Keyboard active states are maintained by their respective controllers.

### Keyboard Shortcuts

- `HotKeyCenter` uses `InstallEventHandler(GetApplicationEventTarget(), ...)` to receive `kEventHotKeyPressed` and dispatches by `SwitchID`; if an action fails while the panel is closed, it opens the panel to show a toast.
- Recording uses a local `NSEvent` monitor; a global capture center ensures only one recorder listens at a time, and clicking elsewhere cancels recording automatically.

---

## Verification Log

Verification environment: macOS 27.3 (Darwin 27.3.0, arm64), Xcode 27.3, Swift 6.4.4; system provides macOS 26+ Liquid Glass APIs (`.glassEffect`).

### Builds

| Command | Result |
|---|---|
| `xcodebuild -project OneSwitch.xcodeproj -scheme OneSwitch -configuration Debug -derivedDataPath /tmp/OneSwitchFinalDebug clean build` | **BUILD SUCCEEDED**; no Swift compiler warnings other than the `appintentsmetadataprocessor` metadata skip notice |
| `xcodebuild -project OneSwitch.xcodeproj -scheme OneSwitch -configuration Release -derivedDataPath /tmp/OneSwitchFinalRelease clean build` | **BUILD SUCCEEDED**; ad-hoc signed, bundle id `dev.menmapro.OneSwitch`; panel displays normally after Release launch |

### Runtime Verification (via real UI clicks cross-checked with system state)

| Item | Method | Result |
|---|---|---|
| Panel display, glass material, menu bar positioning | Screenshot after launch; left/right click on status item | Pass; right-click menu shows all four items |
| Hide Desktop Icons | Click switch, read `com.apple.finder CreateDesktop` 1→0→1 | Pass |
| Dark Mode | Click switch, read `AppleInterfaceStyle` Dark ↔ unset (Light) | Pass; restored to Dark |
| Keep Awake | Click switch, `pmset -g assertions` shows two OneSwitch assertions; disappear after second click | Pass |
| Screen Saver | Click enters system screen saver; Esc exits | Pass |
| Connect AirPods | Click triggers Bluetooth prompt; after allowing, paired Redmi Buds 5 Pro found; connection failure shows clear Toast (device not responding) | Permission and discovery pass; headset was powered off so live connection not completed |
| Focus Mode | Click triggers Focus Status prompt; real state shown after allowing; without shortcut shows guidance Toast | Permission and status read pass; switching requires creating the shortcut |
| Night Shift | Click switch, directly read `active` byte of `CBBlueLightClient getBlueLightStatus:` true→false→true | Pass; restored to on |
| True Tone | Click switch, directly read `CBTrueToneClient enabled` true→false→true | Pass; restored to on |
| Low Power Mode | Click prompts for admin auth; state 0→1→0 with UI in sync | Pass; restored to off |
| Auto-hide Dock | Read `com.apple.dock autohide` 0→1→0 | Pass |
| Hide Widgets | Read `com.apple.windowmanager StandardHideWidgets` 0→1→0 | Pass |
| Mute Microphone | Directly read default input CoreAudio mute property 0→1→0 with volume unchanged at 0.70 | Pass |
| Show Hidden Files | Read `com.apple.finder AppleShowAllFiles` 0→1→0 | Pass |
| Clean Screen | Click shows full-screen black overlay and hint; exits via click and Esc without crashing | Pass |
| Presentation Mode | After enabling, CreateDesktop=0, StandardHideWidgets=1, assertions exist; all restored on disable | Pass |
| Screen Resolution | Selecting 1920×1200 changes `CGDisplayPixelsWide` to 1920; re-selecting 1710×1107 restores it; panel re-docks to menu bar | Pass |
| Shortcuts | Recorded ⌃⌥⌘K for Keep Awake in Settings; pressing hotkey twice with Settings open/closed creates and releases assertion | Pass |
| Switch show/hide & reorder | Hiding two switches with eye buttons changed panel height 624→568; moving Dark Mode up made it first | Pass |
| Appearance | Switching Clear / Tinted, Dark / Light and slider updates panel immediately and persists | Pass |
| Lock Keyboard | Click triggers Accessibility guidance and shows explanation + "Open Settings" toast | Permission and fallback path pass; key interception not tested because Accessibility was not granted in automation |
| Lock Screen | Standalone probe confirmed `SACLockScreenImmediate` symbol resolves | Not triggered in automation (to avoid locking the session); requires manual click |
| Launch at Login | UI correctly reads `SMAppService` status and explains app must be in Applications | Build was in DerivedData, so full login cycle not verified |

> After testing, the following were restored: system Dark Mode, Night Shift on, True Tone on, microphone unmuted, Low Power Mode off, desktop icons visible, Dock auto-hide off, widgets visible, hidden files hidden, Keep Awake off, resolution 1710×1107. Automation, Bluetooth, and Focus Status permissions granted to OneSwitch during testing were left in place.

---

## Known Limitations & Trade-offs

1. **Private APIs are not allowed on the App Store**: Night Shift and True Tone use CoreBrightness private clients, and Lock Screen uses a private `login.framework` symbol. All are resolved at runtime (`dlopen` / `dlsym` / Objective-C runtime); if missing, the switch is disabled with an explanation and never crashes.
2. **Focus Mode cannot be written via public APIs**: A user-created shortcut is required. Alternatively, change the name in General settings to an existing shortcut containing a "Set Focus" action.
3. **AirPods connection depends on device state**: `IOBluetoothDevice.openConnection()` only works on paired, reachable devices; the test headset Redmi Buds 5 Pro returned "device not responding" when powered off. After connecting, system default output switches to the same-named CoreAudio device (keeps original output if no match is found). Battery level is not read, and no private Bluetooth advertising protocol is used.
4. **Low Power Mode always asks for an admin password**: Required by `pmset`; there is no persistent privileged helper. Passwordless toggling would require manual sudoers configuration by the user, which this app intentionally avoids.
5. **Lock Keyboard depends on Accessibility permission**: If `CGEventTap` fails after permission was granted earlier, you are prompted to relaunch or re-authorize. Unlock via the floating HUD in the top-right corner; the mouse is unaffected.
6. **Launch at login depends on location and signing**: `SMAppService` may return `.notFound` for apps outside `/Applications` or without stable signing. This project uses ad-hoc signing; for distribution to other machines, sign with your own Developer ID and notarize.
7. **Screen Resolution**: Only lists modes of the main display where `isUsableForDesktopGUI` is true, deduplicated by point size with HiDPI preferred. Mirrored, remote, or virtual displays may expose only one mode.
8. **macOS 15–25 appearance fallback**: `#available` branches use `NSVisualEffectView` and `.ultraThinMaterial`; the current environment was macOS 26, and no visual regression pass has been run on physical macOS 15 hardware.
9. **Toggling Dock auto-hide / desktop icons / hidden files / widgets restarts system processes**: Finder, Dock, or WindowManager refreshes briefly, which may affect unsaved window states. This is inherent to the `defaults` mechanism.
10. **No App Sandbox or notarization**: Sandbox is off to allow shell commands, Bluetooth, and private frameworks — a deliberate trade-off for a utility of this kind.

---

## License

This project is licensed under the [GNU General Public License v3.0](LICENSE) (GPL-3.0).
