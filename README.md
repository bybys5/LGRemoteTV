# LGRemoteTV

> **Apple TV (tvOS) 专用应用** — 通过局域网无红外控制老款 LG webOS 电视的音量与画质模式切换。

---

## 项目背景

很多家庭都在用 **Apple TV** 搭配早期的 **LG webOS 智能电视**（尤其是 2015–2017 年的老款机型），日常使用中会遇到几个非常头疼的限制：

1. **不想用红外线，但 HDMI-CEC 控不了电视内置喇叭音量**：即使打开了 LG 的 SIMPLINK（HDMI-CEC），老款 LG webOS 电视在使用**内置扬声器**时往往会忽略 Apple TV 发出的 CEC 音量指令，只能用红外对准电视，或者掏手机打开 LG ThinQ App。
2. **无法自动切换「游戏模式」**：老款电视仅支持 HDMI 2.0，没有 HDMI 2.1 ALLM（自动低延迟模式），且早期 webOS（如 webOS 2.0）**没有开放**直接修改 `pictureMode` 的局域网 API（`settings/setSystemSettings`、`createAlert` 等接口均返回 `404`）。
3. **Eco 模式弹窗卡流程**：在部分老款 LG 电视的二级画质菜单里，只要经过或离开 `Eco` 模式就会弹出确认窗口，导致简单的方向键宏很容易卡死。
4. **但电视其实支持局域网控制**：既然 LG ThinQ 能不靠红外控制音量，说明电视本身在局域网内开放了 **webOS SSAP（WebSocket）** 接口与虚拟遥控通道。

因此诞生了 **LGRemoteTV**：直接在 **Apple TV** 上运行一个极简、零外部依赖的原生 tvOS App，让你拿着 Apple TV 遥控器就能通过局域网**无红外调音量**、**一键切换游戏/标准/Eco/直播等画质模式**（并自动绕开 Eco 确认弹窗）。

---

## 适用电视与版本说明（老款 LG 推荐）

本项目**专为老款 LG webOS 电视优化**（特别是无原生 Apple HomeKit、无 ALLM、且未开放画质 API 的早期 webOS 机型）：

- **实测验证机型**：**LG 55UF7710-JF**（2015 年款 4K 电视）
- **实测系统与固件**：**webOS 2.0**（软件版本 `04.06.25`）
- **推荐适用范围**：
  - **最适合**：**webOS 2.0 / webOS 3.x** 等老款 LG 智能电视（使用 `ws://<电视IP>:3000` 明文 SSAP 协议，不支持 HomeKit，内置喇叭不支持 HDMI-CEC 调音量）；
  - **判断你的电视是否兼容**：只要你的 LG 电视和 Apple TV 在同一局域网，且能用官方 **LG ThinQ** 手机 App 控制音量，通常都可以使用本应用。

*(注：不同地区/年份的 LG 电视，其二级画质菜单的顺序或按键延迟可能略有差异。如果呼出菜单较慢或画质项位置不同，可在 App 右上角「设置」中微调等待时间、向下步数及菜单键 `MENU` / `QMENU`。)*

---

## 核心功能

- **纯局域网无红外控音量**：实时读取电视当前音量与音频输出状态，支持 `-5 / -1 / 静音 / +1 / +5`、常用音量一键直达（`0 / 5 / 10 / 15 / 22 / 30`）；在 App 内按 Siri Remote 的 **播放/暂停键** 可快速静音。
- **一键画质模式切换（自动绕开 Eco 弹窗）**：
  - 主界面 6 大常用画质一键直达：`游戏` · `标准` · `Eco` · `运动` · `专家1` · `直播`；
  - 针对 9 档首尾循环画质列表（`鲜艳 → 标准 → Eco → 直播 → 运动 → 游戏 → 照片 → 专家1 → 专家2`），非 Eco 模式之间互切时**自动选择不经过 Eco 的循环方向**，避免弹窗打断；进出 `Eco` 时则自动等待并发送确认点击；
  - 内置全屏 **「校准」** 页面：可一键同步电视当前实际所处的画质（不发按键），同时提供 `鲜艳 / 照片 / 专家2` 扩展画质及备用虚拟 LG 方向键遥控器。
- **零外部服务器、零内网配置残留**：仓库与安装包中**不包含任何预设内网 IP 或配对密钥**，所有用户拿到后只需填写自己电视的局域网 IP 即可安全使用。

---

## 安装与首次配置

> **重要**：本项目源码与发布包中**未预置任何 IP 地址或配对凭证**，安装后请先填写你自己的 LG 电视局域网 IP。

### 1. 安装到 Apple TV

- **方式 A（推荐，使用预编译 IPA）**：从本仓库 **Releases** 下载 `LGRemoteTV-v1.0.0-unsigned.ipa`，使用 **Sideloadly**、**AltStore** 或 **Xcode** 签名并安装到 Apple TV。
- **方式 B（Xcode 源码编译）**：
  1. 用 Xcode 打开 `LGRemoteTV.xcodeproj`；
  2. 在 `Signing & Capabilities` 中选择你自己的 Apple ID Team（必要时修改 `Bundle Identifier`）；
  3. 在 Apple TV 打开 `设置 → 遥控器与设备 → 遥控器 App 与设备`，在 Xcode `Window → Devices and Simulators` 中无线配对你的 Apple TV；
  4. 选中你的 Apple TV，按 `⌘ + R` 安装运行。

### 2. 填写自己的电视 IP 并配对

1. 确保 **Apple TV 与 LG 电视连接在同一个局域网**；
2. 在 LG 电视上查看本机局域网 IP（通常位于 `设置 → 网络 → Wi-Fi 连接 / 有线连接` 中）；
3. 首次打开 **LGRemoteTV** 时，如系统弹出「允许访问本地网络」提示，请选择 **允许**；
4. 点击界面右上角 **「设置」** → 输入你自己的 LG 电视局域网 IP → 点击 **「保存 IP 并重新连接」**；
5. 电视屏幕弹出连接授权提示时，用 LG 原装遥控器点击 **「允许 / 是」**（配对凭证会自动保存在 Apple TV 本地，之后打开即连，无需重复确认）；
6. 点击右下角 **「校准」**，点选电视当前所处的画质模式对齐状态，即可开始一键切换！

---

## 目录结构

```text
.
├── LGRemoteTV.xcodeproj         # tvOS Xcode 工程
└── LGRemoteTV/
    ├── LGRemoteTVApp.swift      # 应用入口与前后台自动重连
    ├── LGWebOSClient.swift      # LG webOS SSAP / PointerInputSocket 客户端与画质路径规划
    ├── ContentView.swift        # 主界面与全屏画质校准 / 备用虚拟遥控页
    ├── SettingsView.swift       # 电视 IP、配对重置、宏延迟与按键设置
    ├── Info.plist               # 本地网络权限与 ATS 配置
    └── Assets.xcassets          # tvOS 分层 LG 图标与 Top Shelf 资源
```

---

## 平台与使用说明

- **本应用专为 Apple TV（tvOS）开发与使用**，支持 **Apple TV 4K / Apple TV HD（tvOS 17.0 及以上）**，通过 Siri Remote 方向键与确认键操作（不支持在 iPhone / iPad / Mac 上直接安装运行）。
- **关于物理遥控器 `+ / -` 键**：由于 tvOS 系统限制第三方应用无法拦截或全局代理 Siri Remote 的物理音量键，本应用通过在 App 界面内操作实现无红外音量控制。
- **关于个人免费签名**：使用免费 Apple ID 通过 Xcode / Sideloadly 侧载到 Apple TV 的应用每 7 天需要重新签名一次；拥有付费 Apple Developer 账号可签名 1 年。

## License

[MIT](LICENSE)
