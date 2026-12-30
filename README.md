# OneSwitch

[中文](README.md) | [English](README.en.md)

一个用 **SwiftUI + AppKit** 从零实现的 macOS 菜单栏开关集，目标系统 **macOS 15（Sequoia）及以上**，不依赖任何第三方 UI 框架。

界面按「液态玻璃」思路设计：**整块面板是一块玻璃板，标题、图标与状态文字压在玻璃下；只有开关滑块、按钮、滑块手柄等可交互控件浮在玻璃上**。没有半透明描边卡片、分割线和多余装饰，用留白、对齐和克制的茶色晕染组织层级。

> 独立实现：图标、面板、交互与文案均为原创，不包含 Fireball Studio 的商标、素材或代码，与 Fireball Studio 无关。

<p align="center">
  <img src="docs/images/panel-zh.webp" width="60%" alt="OneSwitch 简体中文面板">
</p>

---

## 功能

### 18 个开关

| 开关 | 系统能力 | 真实性 | 权限 / 限制 |
|---|---|---|---|
| 隐藏桌面图标 | `defaults write com.apple.finder CreateDesktop` + 重启 Finder | 真系统设置 | 无额外权限；Finder 会短暂重启 |
| 深色模式 | AppleScript 控制 System Events 的 `appearance preferences` | 真系统外观 | 首次需要「自动化」权限；失败时提示并可跳转系统设置 |
| 保持唤醒 | `IOPMAssertionCreateWithName`，同时阻止空闲系统休眠与熄屏 | 真电源断言 | 无额外权限；退出 App 时自动释放 |
| 屏幕保护 | 启动 `/System/Library/CoreServices/ScreenSaverEngine.app` | 真屏保 | 无额外权限；动作型开关 |
| 连接 AirPods | `IOBluetoothDevice.pairedDevices()` / `openConnection()` / `closeConnection()`，连接后用 CoreAudio 切换默认输出 | 真蓝牙连接 | 首次需要「蓝牙」权限；设备需已配对并开机在附近。实际能否连接取决于耳机状态，失败会给出原因 |
| 专注模式 | `/usr/bin/shortcuts run <名称>` 运行快捷指令；`INFocusStatusCenter` 读取状态 | 真快捷指令 + 受限状态读取 | 需要「专注状态」授权，并需在「快捷指令」App 里创建含「设定专注模式（切换）」动作的快捷指令，默认名称 `OneSwitch Focus`。未授权读取时只记录本地最近状态 |
| 夜览 | `CoreBrightness.framework` 的 `CBBlueLightClient` 动态调用 | **私有 API** | 无额外权限；系统更新后可能失效，不可用时自动禁用并提示。状态取 `getBlueLightStatus:` 的 `active` 字节 |
| 原彩显示 | `CoreBrightness.framework` 的 `CBTrueToneClient` 动态调用 | **私有 API** | 仅支持的显示器可用，否则自动禁用并提示 |
| 低电量模式 | `pmset -a lowpowermode 0/1`，通过 `osascript ... with administrator privileges` 提权 | 真电源策略 | 每次切换都会弹出管理员密码对话框；取消会提示；不支持的 Mac 自动禁用 |
| 自动隐藏 Dock | `defaults write com.apple.dock autohide` + 重启 Dock | 真系统设置 | 无额外权限；Dock 会短暂重启 |
| 隐藏小组件 | `defaults write com.apple.WindowManager StandardHideWidgets` / `StageManagerHideWidgets` + 重启 WindowManager | 真系统设置 | 无额外权限；窗口管理器会短暂刷新 |
| 静音麦克风 | CoreAudio 设置默认输入设备的 `kAudioDevicePropertyMute`；不支持时把 `VolumeScalar` 归零并记住恢复音量 | 真音频设置 | 无额外权限 |
| 锁定键盘 | `CGEventTap` 拦截 `keyDown` / `keyUp` / `flagsChanged`，屏幕右上角显示可点击的解锁 HUD | 真事件拦截 | 需要「辅助功能」权限；鼠标仍可使用。未授权时给出说明和「打开设置」按钮 |
| 锁定屏幕 | `login.framework` 的 `SACLockScreenImmediate` 动态符号；失败时退回 System Events 发送 ⌃⌘Q | **私有符号** + 兜底脚本 | 无额外权限（兜底需要辅助功能） |
| 显示隐藏文件 | `defaults write com.apple.finder AppleShowAllFiles` + 重启 Finder | 真系统设置 | 无额外权限；Finder 会短暂重启 |
| 清屏 | 为每块屏幕创建 `.screenSaver` 层级的纯黑无边框窗口，点击任意位置或按 Esc 退出，切换应用也会退出 | 真全屏遮罩 | 无额外权限；动作型开关 |
| 演示模式 | 组合开关：保存原状态 → 隐藏桌面图标、隐藏小组件、保持唤醒；关闭时逐项恢复 | 真组合操作 | 无额外权限；启动失败会回滚已改动项 |
| 屏幕分辨率 | `CGDisplayCopyAllDisplayModes` + `CGBeginDisplayConfiguration` / `CGConfigureDisplayWithDisplayMode` / `CGCompleteDisplayConfiguration` | 真显示模式切换 | 无额外权限；镜像、远程或虚拟显示器可能只提供一种模式 |

### 菜单栏与面板

- 菜单栏常驻图标为自绘模板图（圆角开关 + 旋钮），随系统菜单栏深浅自动反色。
- 左键点击打开/关闭玻璃面板；右键打开菜单：`打开 OneSwitch`、`设置…`、`关于 OneSwitch`、`退出 OneSwitch`。界面支持简体中文与 English，可在「设置 › 通用 › 语言」中即时切换，无需重启。
- 面板与设置页共用同一块玻璃：切换时窗口尺寸用 `NSAnimationContext` 连续展开/收拢，SwiftUI 侧用 `glassEffectID("slab", in:)`（macOS 26+）或 `matchedGeometryEffect`（macOS 15–25）保持同一块玻璃的连续形变。
- 点击面板外部或按 Esc 关闭面板；系统授权对话框弹出期间会暂时禁止外部点击误关闭。
- 18 个开关默认全部显示；两列网格，面板高度随显示数量自动调整。全部隐藏时提供空状态与「打开设置」。

### 设置

- **开关**：拖拽行排序（`onDrag` / `onDrop`），也可用上下箭头逐项移动；眼睛按钮控制是否显示在面板中；支持「全部显示」「恢复默认顺序」。
- **快捷键**：每个开关可录制一个全局快捷键。点击胶囊后按下组合键；Esc 取消，Delete 清除；至少需要一个修饰键（F1–F20 可单独使用）。快捷键通过 Carbon `RegisterEventHotKey` 注册，不需要辅助功能权限。组合冲突时会抢占原开关的快捷键；被系统占用时保留原设置并提示。录制期间会临时挂起已注册热键，避免误触发。
- **外观**：通透 Clear / 着色 Tinted、墨镜 Dark / 雾面 Light、色调浓度滑杆、恢复默认外观。所有变化立即生效并持久化。
- **通用**：界面语言（跟随系统 / 简体中文 / English，切换后立即生效）、开机自启（`SMAppService.mainApp`）、默认耳机设备选择（自动 / 指定已配对音频设备）、专注模式快捷指令名称、系统权限状态与「打开设置」入口。
- **关于**：原创应用图标、版本信息、设计说明、实现说明、退出与重置所有设置。

### 开机自启

使用 `SMAppService.mainApp.register()` / `unregister()`。**请先把 `OneSwitch.app` 放进「应用程序」文件夹再开启**；从 Xcode 的 DerivedData 或 `/tmp` 直接运行时，系统通常返回 `.notFound`，界面会显示对应说明。若系统要求批准，会提供「打开登录项设置」按钮。

---

## 系统权限一览

| 权限 | 用途 | 触发方式 | 拒绝后的表现 |
|---|---|---|---|
| 自动化（System Events） | 深色模式；锁定屏幕的兜底脚本 | 首次切换深色模式时由 macOS 弹窗询问 | 面板底部 Toast 说明原因，并提供「打开设置」 |
| 辅助功能 | 锁定键盘的 `CGEventTap`；锁定屏幕兜底 | 首次点击「锁定键盘」时调用 `AXIsProcessTrustedWithOptions` 弹出系统引导 | Toast 提示，提供「打开设置」；授权后需再次点击开关 |
| 蓝牙 | 查找并连接已配对的 AirPods / 耳机 | 首次点击「连接 AirPods」或「刷新设备」时由系统询问 | Toast 提示，提供「打开设置」 |
| 专注状态 | 读取专注模式当前状态 | 首次点击「专注模式」时系统询问 | 仍可运行快捷指令，但状态仅按本地最近结果记录 |
| 管理员密码 | 低电量模式（`pmset`） | 每次切换时 macOS 弹出管理员授权对话框 | 取消后 Toast 提示「已取消」 |

无需权限的开关：隐藏桌面图标、保持唤醒、屏幕保护、夜览、原彩显示、自动隐藏 Dock、隐藏小组件、静音麦克风、显示隐藏文件、清屏、演示模式、屏幕分辨率。

`Info.plist`（由 Xcode 构建设置生成）包含：

- `LSUIElement = YES`（不显示 Dock 图标）
- `NSAppleEventsUsageDescription`
- `NSBluetoothAlwaysUsageDescription`
- `NSFocusStatusUsageDescription`

权限说明、版权与显示名通过 `Resources/InfoPlist.xcstrings` 提供简体中文与 English 两套本地化文案；界面文案位于 `Resources/Localizable.xcstrings`。

App Sandbox 关闭（`ENABLE_APP_SANDBOX = NO`），否则无法调用 `defaults`、`killall`、`osascript`、蓝牙与私有框架。工程使用 ad-hoc 签名（`CODE_SIGN_IDENTITY = "-"`），未做公证。

---

## 构建与运行

环境要求：macOS 15+，Xcode（本工程在 Xcode 27.3 / Swift 6.4 工具链、Swift 5 语言模式下构建通过），无需安装任何第三方依赖。

### 预编译包（GitHub Actions）

仓库内置 `.github/workflows/build.yml`，分别构建原生 `arm64`（Apple Silicon）与 `x86_64`（Intel）两个包：

- **触发方式**：推送 `v*` 标签（如 `git tag v1.0.0 && git push origin v1.0.0`）自动构建并发布到 GitHub Releases；也可在 Actions 页面手动运行（`workflow_dispatch`），在运行产物的 Artifacts 中下载。
- **产物命名**：`OneSwitch-<版本>-macOS-arm64.zip` 和 `OneSwitch-<版本>-macOS-x86_64.zip`，并附带 `.sha256` 校验文件。
- **架构校验**：流水线会用 `lipo` 校验产物二进制确实只包含目标架构后再打包。
- **首次打开**：流水线产物使用 ad-hoc 签名、未公证，从浏览器下载后会带隔离属性。解压后放到「应用程序」文件夹，首次可在终端执行：

```bash
xattr -dr com.apple.quarantine /Applications/OneSwitch.app
```

或在「系统设置 → 隐私与安全性」中选择「仍要打开」。也可以直接 fork 后用自己的 Developer ID 签名并公证（在 workflow 中覆盖 `CODE_SIGN_IDENTITY` 与 `DEVELOPMENT_TEAM`）。

### Xcode

```bash
open OneSwitch.xcodeproj
```

选择 `OneSwitch` scheme，运行（⌘R）。App 以菜单栏代理（`LSUIElement`）启动，不会出现在 Dock。

### 命令行

```bash
# Debug
xcodebuild -project OneSwitch.xcodeproj -scheme OneSwitch -configuration Debug \
  -derivedDataPath build build

open build/Build/Products/Debug/OneSwitch.app

# Release
xcodebuild -project OneSwitch.xcodeproj -scheme OneSwitch -configuration Release \
  -derivedDataPath build build
```

或使用 Makefile：

```bash
make build      # Debug 构建
make release    # Release 构建
make run        # 构建并启动 Debug App
make icon       # 重新生成 App 图标 PNG（Scripts/make_icon.swift）
make clean
```

### 开发预览启动参数

以下参数用于截图与调试，不影响正常使用：

```bash
# 直接打开面板 / 设置页 / 分辨率列表（Debug 与 Release 均可用）
open -na build/Build/Products/Debug/OneSwitch.app --args --show-panel
open -na build/Build/Products/Debug/OneSwitch.app --args --show-settings switches
open -na build/Build/Products/Debug/OneSwitch.app --args --show-settings shortcuts
open -na build/Build/Products/Debug/OneSwitch.app --args --show-settings appearance
open -na build/Build/Products/Debug/OneSwitch.app --args --show-settings general
open -na build/Build/Products/Debug/OneSwitch.app --args --show-settings about
open -na build/Build/Products/Debug/OneSwitch.app --args --show-resolution

# 仅 Debug 编译：关闭外部点击自动收起、水平移动面板、覆盖外观
--no-auto-close --panel-shift 180 --tone light --style clear --tint 0.75
```

`--show-settings` 后的 tab 取值为 `switches` / `shortcuts` / `appearance` / `general` / `about`。

---

## 设计取舍

### 1. 一块玻璃，而不是一堆玻璃卡片

- 面板本身是一整块玻璃板；开关单元格**没有**卡片背景、描边、分割线或阴影。悬停时才出现极淡的圆角高亮，用于确认点击目标。
- 只有真正可点击/可拖动的控件浮起玻璃：设置按钮、开关旋钮、动作按钮、快捷键胶囊、滑杆手柄、设置页返回按钮。所有「浮起」控件都使用 `.glassEffect(.clear.interactive(), in:)`（macOS 26+），按压时有系统玻璃透镜反馈。
- 面板玻璃本体使用 `.glassEffect(.regular, in:)` 搭配茶色渐变层：`regular` 负责把桌面背景柔化到不可读，茶色渐变负责统一色温与白字对比度。如果面板也用 `.clear`，浅色网页/壁纸上的背景文字会透出来，白字对比明显下降，因此只在控件上使用 `.clear.interactive()`。

### 2. 墨镜 / 茶色玻璃

- 默认外观为「着色 Tinted + 墨镜 Dark + 75% 浓度」：深茶色渐变叠在 `regular` 玻璃上，既保留壁纸颜色透出的玻璃感，又保证白字在深色和浅色背景上都可读。
- 「通透 Clear」降低茶色与暗化，保留更多背景折射；「雾面 Light」使用浅色茶乳渐变与深色文字；滑杆可进一步调节。
- 窗口外观（`NSAppearance`）会跟随「墨镜/雾面」强制设置，而不是跟随系统深浅，避免系统浅色时玻璃变浅导致白字对比不足。

### 3. 连续圆角超椭圆

- 面板使用 `RoundedRectangle(cornerRadius: 42, style: .continuous)` 实现的连续圆角（squircle 曲线），内部控件使用同心胶囊/连续圆角。
- 最初尝试过整块矩形参数化的超椭圆（n = 4.2），实测发现四个角向内收得太深，面板左上角标题与设置页返回按钮会落到玻璃形状之外。为保证所有内容都压在玻璃下、同时保留 squircle 的连续曲率，最终改用连续圆角。`Superellipse` 形状仍保留在 `DesignSystem.swift` 中供参考。

### 4. 排版与颜色

- 单一暖琥珀强调色（`#FFB04D` 左右，浅色主题使用更深的 `#C2660F`），用于「已开启」状态、动作反馈与选中标记；不再给每个图标分配不同色相，避免彩虹感。
- 全部使用面性 SF Symbols；开启时图标变琥珀色，关闭时保持中性。
- 字号层级克制：面板标题 25 Bold，设置标题 21 Bold，正文 13.5 Semibold，辅助文字 11.5 / 10.5 Medium。
- 间距遵循相关 8pt、次级 18pt、大区块 30–32pt 的关系；设置页不使用卡片，只用留白和标题分组。

### 5. 动效

- 面板 ↔ 设置页：同一块玻璃随窗口尺寸连续展开/收拢（0.36s，自定义缓动），内容交叉淡入；不堆叠渐变、发光或装饰性粒子。
- 开关旋钮滑动使用 `.spring(response: 0.28, dampingFraction: 0.82)`；按钮按压轻微缩放。
- 尊重「减少动态效果」：系统开启该选项时，窗口尺寸变化与按压缩放不做动画。
- 动作型开关（屏幕保护、锁定屏幕）触发后短暂显示琥珀色勾选，再自动复位；清屏在遮罩存在期间保持开启状态。

### 6. macOS 15–25 降级

- `PanelSlab` 在 macOS 15–25 使用 `NSVisualEffectView(.hudWindow, .behindWindow)` + 渐变 + 细边高光 + 阴影，保留相同的连续圆角、间距、字体与颜色。
- 控件降级为 `.ultraThinMaterial` 填充 + 渐变描边。
- 说明：本次构建环境为 macOS 26（27.3 内核版本）；macOS 15–25 的降级路径通过了编译与可用性检查，但未在真实的 macOS 15 机器上做视觉验证。

---

## 实现结构

```text
OneSwitch.xcodeproj/           手写 Xcode 工程（file-system synchronized groups）
OneSwitch/
  App/
    OneSwitchApp.swift         @main SwiftUI App + NSApplicationDelegateAdaptor
    AppDelegate.swift          启动、依赖装配、调试启动参数
    PanelController.swift      NSStatusItem、透明无边框 NSPanel、定位、展开动画、右键菜单
    MenuBarIcon.swift          自绘模板菜单栏图标
    DebugLog.swift             Debug 日志（Release 中为空实现）
  Models/
    SwitchModels.swift         SwitchID、SwitchCatalog（标题/图标/说明）、快照模型
    AppModel.swift             路由、顺序、隐藏、快捷键、外观、语言、持久化
    KeyCombo.swift             键码/修饰键、Carbon 映射、按键显示名
  Support/
    Localization.swift         语言枚举、lproj Bundle 解析、L10n 动态取词
  Services/
    SwitchService.swift        服务协议
    SwitchManager.swift        状态刷新（3 秒轮询，面板可见时）、切换、Toast、并发保护
    DefaultsServices.swift     通用 defaults + killall 开关
    AppearancePowerServices.swift 深色模式、保持唤醒、屏保、低电量模式、锁屏、演示模式
    CoreBrightnessServices.swift  夜览 / 原彩动态调用桥
    BluetoothServices.swift    AirPods / 耳机连接与音频输出路由
    AudioServices.swift        CoreAudio 输入静音与设备工具
    FocusService.swift         快捷指令 + 专注状态
    DisplayServices.swift      分辨率枚举与切换
    InputLockServices.swift    清屏遮罩、键盘事件拦截、解锁 HUD
    HotKeyCenter.swift         Carbon 全局热键
    SystemSupport.swift        开机自启、权限状态
    Shell.swift                子进程封装、defaults 读写、错误映射
  UI/
    DesignSystem.swift         Theme、Metrics、Squircle、GlassSurface、GlassToggle 等
    PanelRootView.swift        根视图、玻璃板、路由切换、Toast 叠加
    PanelView.swift            面板头部、两列开关网格、空状态、页脚
    SwitchCell.swift           单元格（整格可点，内部无嵌套按钮）
    ToastView.swift            错误/成功提示
    ResolutionPickerView.swift 分辨率选择页
    SettingsView.swift         设置壳、标签、分组、分段控件、滑杆
    SwitchesSettingsView.swift 显示/隐藏与排序
    ShortcutRecorderButton.swift 快捷键录制与全局捕获中心
    ShortcutsSettingsView.swift 快捷键列表
    AppearanceSettingsView.swift 外观设置
    GeneralSettingsView.swift  启动、耳机、专注、权限
    AboutSettingsView.swift    关于页
  Resources/Assets.xcassets/   AppIcon（自绘 PNG）、AccentColor
  Resources/Localizable.xcstrings  String Catalog（en / zh-Hans）
  Resources/InfoPlist.xcstrings    InfoPlist 本地化（权限说明、版权、显示名）
Scripts/make_icon.swift       用 CoreGraphics 生成 16–1024 的原创图标
Makefile / README.md
```

### 状态同步

- 面板打开时每 3 秒刷新全部开关状态；切换开关后立即以服务返回的快照更新 UI。
- 正在切换的开关会跳过轮询覆盖；外部变化（例如用系统设置改了夜览）会在下一次刷新时同步。
- 动作型开关（屏幕保护、锁定屏幕）成功后显示 1.6 秒成功态；清屏、锁定键盘的开启状态由各自控制器维护。

### 快捷键

- `HotKeyCenter` 用 `InstallEventHandler(GetApplicationEventTarget(), ...)` 接收 `kEventHotKeyPressed`，按 `SwitchID` 索引触发对应开关；面板未打开时触发出错会自动打开面板显示 Toast。
- 录制时使用本地 `NSEvent` 监听；全局捕获中心保证同一时间只有一个录制器在监听，点击其他位置会自动取消。

---

## 验证记录

验证环境：macOS 27.3（Darwin 27.3.0，arm64），Xcode 27.3，Swift 6.4.4；系统提供 macOS 26+ 的 Liquid Glass API（`.glassEffect`）。

### 构建

| 命令 | 结果 |
|---|---|
| `xcodebuild -project OneSwitch.xcodeproj -scheme OneSwitch -configuration Debug -derivedDataPath /tmp/OneSwitchFinalDebug clean build` | **BUILD SUCCEEDED**；除 `appintentsmetadataprocessor` 的元数据跳过提示外，无 Swift 编译警告 |
| `xcodebuild -project OneSwitch.xcodeproj -scheme OneSwitch -configuration Release -derivedDataPath /tmp/OneSwitchFinalRelease clean build` | **BUILD SUCCEEDED**；ad-hoc 签名，bundle id `dev.menmapro.OneSwitch`；Release 启动后面板正常显示 |

### 运行时验证（通过真实 UI 点击与系统状态对照）

| 项目 | 验证方式 | 结果 |
|---|---|---|
| 面板显示、玻璃材质、菜单栏定位 | 启动后截图；左键/右键状态栏图标 | 通过；右键菜单四项完整显示 |
| 隐藏桌面图标 | 点击开关，读取 `com.apple.finder CreateDesktop` 1→0→1 | 通过 |
| 深色模式 | 点击切换，读取 `AppleInterfaceStyle` Dark ↔ 无键（浅色） | 通过；已恢复深色 |
| 保持唤醒 | 点击开关，`pmset -g assertions` 出现两条 OneSwitch 断言；再点关闭后消失 | 通过 |
| 屏幕保护 | 点击后进入系统屏保；按 Esc 退出 | 通过 |
| 连接 AirPods | 点击后触发蓝牙权限询问；允许后发现已配对音频设备 Redmi Buds 5 Pro；连接失败时显示明确 Toast（设备无响应） | 权限与发现链路通过；因测试耳机未开机，未完成真实连接 |
| 专注模式 | 点击后触发专注状态授权；允许后显示真实状态；未创建快捷指令时显示创建指引 Toast | 权限与状态读取通过；快捷指令切换需用户创建快捷指令后使用 |
| 夜览 | 点击开关，直接读取 `CBBlueLightClient getBlueLightStatus:` 的 `active` 字节 true→false→true | 通过；已恢复开启 |
| 原彩显示 | 点击开关，直接读取 `CBTrueToneClient enabled` true→false→true | 通过；已恢复开启 |
| 低电量模式 | 点击后弹出管理员授权；状态 0→1→0，界面同步更新 | 通过；已恢复关闭 |
| 自动隐藏 Dock | 读取 `com.apple.dock autohide` 0→1→0 | 通过 |
| 隐藏小组件 | 读取 `com.apple.windowmanager StandardHideWidgets` 0→1→0 | 通过 |
| 静音麦克风 | 直接读取默认输入设备 CoreAudio 属性 mute 0→1→0，音量保持 0.70 | 通过 |
| 显示隐藏文件 | 读取 `com.apple.finder AppleShowAllFiles` 0→1→0 | 通过 |
| 清屏 | 点击后出现全屏黑色遮罩与提示；点击退出、按 Esc 退出均验证；App 不崩溃 | 通过 |
| 演示模式 | 开启后 CreateDesktop=0、StandardHideWidgets=1、断言存在；关闭后全部恢复 | 通过 |
| 屏幕分辨率 | 选择 1920×1200 后 `CGDisplayPixelsWide` 变为 1920；再选 1710×1107 恢复；面板自动重新贴合菜单栏 | 通过 |
| 快捷键 | 在设置页为「保持唤醒」录制 ⌃⌥⌘K；关闭/保持设置页时按两次热键，断言创建与释放 | 通过 |
| 开关显示/隐藏、排序 | 眼睛按钮隐藏两个开关后面板高度 624→568；上移「深色模式」后顺序变为第一项 | 通过 |
| 外观 | 切换 Clear / Tinted、Dark / Light 与滑杆，面板即时变化并持久化 | 通过 |
| 锁定键盘 | 点击后触发辅助功能引导，显示说明与「打开设置」Toast | 权限与降级路径通过；自动化环境未给 App 授予辅助功能权限，未实测按键拦截 |
| 锁定屏幕 | 通过独立探针确认 `SACLockScreenImmediate` 符号可解析 | 未在自动化中触发（避免锁定当前会话），需人工点击验证 |
| 开机自启 | 界面正确读取 `SMAppService` 状态并提示需移动到「应用程序」 | 构建位于 DerivedData，未完成真实登录周期验证 |

> 测试结束后已恢复：系统深色模式、夜览开启、原彩开启、麦克风未静音、低电量模式关闭、桌面图标可见、Dock 不自动隐藏、小组件可见、隐藏文件不显示、保持唤醒关闭、分辨率 1710×1107。测试期间授予 OneSwitch 的自动化、蓝牙、专注状态权限保留在系统中。

---

## 已知限制与取舍

1. **私有 API 不在 App Store 允许范围内**：夜览、原彩使用 CoreBrightness 私有客户端，锁屏使用 login.framework 私有符号。这些调用全部通过运行时解析（`dlopen` / `dlsym` / Objective-C runtime），缺失时禁用开关并说明原因，不会崩溃。
2. **专注模式无法用公开 API 直接写入**：必须由用户创建快捷指令。若不想创建，可在「通用」中把名称改成已有的、包含「设定专注模式」动作的快捷指令。
3. **AirPods 连接依赖设备状态**：`IOBluetoothDevice.openConnection()` 只能对已配对且可连接的设备生效；测试设备 Redmi Buds 5 Pro 未开机时返回「设备无响应」。连接成功后会把系统默认输出切到同名 CoreAudio 设备（找不到同名输出设备时保持原输出）。不读取耳机电量，也不使用私有 Bluetooth 广播协议。
4. **低电量模式每次都要管理员授权**：这是 `pmset` 的系统要求，没有常驻提权 helper。若希望免密码，需要用户自行配置受限 sudoers，本 App 不这样做。
5. **锁定键盘依赖辅助功能权限**：首次授权后若 `CGEventTap` 创建失败，会提示重新打开 App 或重新授权。解锁入口是屏幕右上角的悬浮 HUD，鼠标不受影响。
6. **开机自启依赖 App 位置与签名**：`SMAppService` 对未放入 `/Applications` 或未稳定签名的 App 可能返回 `.notFound`。本工程使用 ad-hoc 签名；如需分发给其他机器，建议使用自己的 Developer ID 签名并公证。
7. **屏幕分辨率**：只列出主显示器且 `isUsableForDesktopGUI` 的模式，按点数去重并优先 HiDPI。镜像、远程桌面或虚拟显示器可能只返回一种模式。
8. **macOS 15–25 外观降级**：代码通过 `#available` 分支编译，使用 `NSVisualEffectView` 与 `.ultraThinMaterial`；当前环境为 macOS 26，未在 macOS 15 真机上做视觉回归。
9. **隐藏 Dock / 隐藏桌面图标 / 显示隐藏文件 / 隐藏小组件会重启系统进程**：Finder、Dock、WindowManager 会短暂刷新，未保存的窗口状态可能受影响。这是 `defaults` 方案生效所必需的。
10. **未做 App Sandbox 与公证**：为了调用系统命令行、蓝牙和私有框架，Sandbox 关闭；这是本工具类 App 的取舍。

---

## 许可证

本项目基于 [GNU General Public License v3.0](LICENSE)（GPL-3.0）开源。
