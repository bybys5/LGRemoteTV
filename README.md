# LGRemoteTV — Apple TV (tvOS) 无红外控制 LG webOS 电视

一个专为 **Apple TV (tvOS)** 打造的原生 SwiftUI 应用，通过 **LG webOS SSAP (WebSocket)** 局域网协议，在**不使用红外线（IR）**的情况下直接控制 LG 电视的**音量**与**画质模式切换**。

> 实测硬件：**LG 55UF7710-JF**（2015 款，**webOS 2.0 / 固件 `04.06.25`**），兼容支持局域网 SSAP（端口 `3000`）的 LG webOS 电视。

---

## 为什么需要这个项目？

1. **LG 电视内置扬声器不支持 HDMI-CEC 调音量**：即使打开 SIMPLINK（HDMI-CEC），大多数 LG webOS 电视在使用内置扬声器时仍会忽略 Apple TV 发出的 CEC 音量指令，迫使遥控器退回红外线（IR）。
2. **webOS 2.0 不支持 HDMI 2.1 ALLM，也不开放画质 API**：老款 webOS 2.0 的 `settings/setSystemSettings` 与 `createAlert` 均返回 `404`，无法直接通过 API 改画质模式。
3. **本项目的解法**：
   - **音量**：走 LG webOS SSAP 局域网 WebSocket（`ssap://audio/*`），毫秒级无红外直控；
   - **画质模式**：通过 `PointerInputSocket` 虚拟遥控通道（`MENU → ↓ → CLICK → ←/→ → EXIT`）精准进入二级画质菜单，并内置**循环路径规划算法**——在 9 档首尾循环的画质列表中，非 Eco 模式互切时**自动选择绕开 Eco 的方向**，彻底避免触发 Eco 确认弹窗；进出 Eco 时则自动等待并发送确认点击。

---

## 功能特性

- **零外部服务器**：tvOS App 直接通过局域网 WebSocket 连接电视，打开即用；
- **无红外音量控制**：实时显示电视当前音量与音频输出，支持 `-5 / -1 / 静音 / +1 / +5`、快捷音量档位（`0 / 5 / 10 / 15 / 22 / 30`），在 App 内按 Siri Remote 播放/暂停键一键静音；
- **一键画质模式切换**：
  - 主界面 6 大常用画质直达：`游戏` · `标准` · `Eco` · `运动` · `专家1` · `直播`；
  - 9 档循环自动绕开 Eco 弹窗算法（适配顺序：`鲜艳 → 标准 → Eco → 直播 → 运动 → 游戏 → 照片 → 专家1 → 专家2`）；
  - 全屏「校准」页：可一键无感同步电视当前画质（不发按键），并包含 `鲜艳 / 照片 / 专家2` 扩展画质与备用虚拟 LG 方向键遥控器。

---

## 目录结构

```text
.
├── LGRemoteTV.xcodeproj         # Xcode 工程文件
└── LGRemoteTV/
    ├── LGRemoteTVApp.swift      # App 入口与前后台自动重连
    ├── LGWebOSClient.swift      # LG webOS SSAP / PointerInputSocket 客户端与画质路径规划
    ├── ContentView.swift        # 主界面与全屏画质校准/备用遥控页
    ├── SettingsView.swift       # 电视 IP、配对重置、宏延迟与下键步数设置
    ├── Info.plist               # 局域网权限与 ATS 配置
    └── Assets.xcassets          # tvOS App Icon 与 Top Shelf 素材
```

---

## 安装与使用

### 方式 A：使用预编译 `.ipa` 侧载安装（推荐）

从本仓库的 **Releases** 下载 `LGRemoteTV-v1.0.0-unsigned.ipa`，使用 **Sideloadly**、**AltStore** 或 **Xcode** 重签并安装到 Apple TV。

### 方式 B：用 Xcode 编译安装到 Apple TV

1. 用 Xcode 打开 `LGRemoteTV.xcodeproj`；
2. 选中 `LGRemoteTV` Target → `Signing & Capabilities` → 选择你的 Apple ID Team（如需避免冲突，可修改 `Bundle Identifier`）；
3. 在 Apple TV 打开 `设置 → 遥控器与设备 → 遥控器 App 与设备`，在 Xcode `Window → Devices and Simulators` 中无线配对你的 Apple TV；
4. 选中目标设备，按 `⌘ + R` 编译安装。

### 首次连接配置

1. 首次打开 App 若提示「允许访问本地网络」，请选择 **允许**；
2. 点右上角 **「设置」**，填入你 LG 电视的局域网 IP（可在电视网络设置中查看），点 **「保存 IP 并重新连接」**；
3. 电视屏幕弹出连接请求时，用 LG 遥控器点击 **「允许 / 是」**（配对凭证会自动保存在本地，之后免确认秒连）；
4. 点右下角 **「校准」** 选中电视当前实际所处的画质模式，之后即可享受一键切换！

---

## 说明与限制

- **关于物理 Siri Remote `+ / -` 键**：由于 tvOS 系统不允许第三方 App 拦截或全局代理遥控器物理音量键，本应用通过在 App 内操作实现无红外音量调节。
- **关于个人免费签名**：使用免费个人 Apple ID 通过 Xcode / Sideloadly 侧载的 tvOS 应用每 7 天需要重新签名一次（拥有 Apple Developer 账号可签 1 年）。

## License

[MIT](LICENSE)
