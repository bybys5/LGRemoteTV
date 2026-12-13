import Foundation
import Combine

/// LG 55UF7710-JF (webOS 2.0 / 04.06.25) 二级画质菜单的完整循环顺序（共 9 项，首尾循环）
enum LGPictureMode: Int, CaseIterable, Identifiable, Hashable {
    case vivid = 0      // 鲜艳
    case standard = 1   // 标准
    case eco = 2        // Eco（进出均需确认弹窗）
    case cinema = 3     // 直播
    case sports = 4     // 运动
    case game = 5       // 游戏
    case photo = 6      // 照片
    case expert1 = 7    // 专家1
    case expert2 = 8    // 专家2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .vivid: return "鲜艳"
        case .standard: return "标准"
        case .eco: return "Eco"
        case .cinema: return "直播"
        case .sports: return "运动"
        case .game: return "游戏"
        case .photo: return "照片"
        case .expert1: return "专家1"
        case .expert2: return "专家2"
        }
    }

    var symbol: String {
        switch self {
        case .vivid: return "sun.max.fill"
        case .standard: return "tv.fill"
        case .eco: return "leaf.fill"
        case .cinema: return "film.fill"
        case .sports: return "figure.run"
        case .game: return "gamecontroller.fill"
        case .photo: return "photo.fill"
        case .expert1: return "slider.horizontal.3"
        case .expert2: return "slider.vertical.3"
        }
    }

    /// 主界面优先展示的 6 个常用一键模式（第一行：游戏/标准/Eco；第二行：运动/专家1/直播）
    static let featured: [LGPictureMode] = [.game, .standard, .eco, .sports, .expert1, .cinema]
}

/// LG webOS SSAP (WebSocket) 客户端，专为 LG 55UF7710-JF (webOS 2.0 / 04.06.25) 深度定制
@MainActor
final class LGWebOSClient: ObservableObject {
    enum ConnectionState: Equatable {
        case disconnected
        case connecting
        case waitingForPairing
        case connected
        case error(String)

        var label: String {
            switch self {
            case .disconnected: return "未连接"
            case .connecting: return "连接中..."
            case .waitingForPairing: return "请在电视点「允许」"
            case .connected: return "已连接"
            case .error(let msg): return "连接异常: \(msg)"
            }
        }
    }

    static let defaultIP = ""
    static let defaultClientKey = ""

    @Published var tvIP: String {
        didSet { UserDefaults.standard.set(tvIP, forKey: "lg_tv_ip") }
    }
    @Published var clientKey: String {
        didSet { UserDefaults.standard.set(clientKey, forKey: "lg_tv_client_key") }
    }
    @Published var menuButtonName: String {
        didSet { UserDefaults.standard.set(menuButtonName, forKey: "lg_tv_menu_button_v2") }
    }
    @Published var macroDelayMs: Int {
        didSet { UserDefaults.standard.set(macroDelayMs, forKey: "lg_tv_macro_delay_ms_v3") }
    }
    @Published var menuDownSteps: Int {
        didSet { UserDefaults.standard.set(menuDownSteps, forKey: "lg_tv_menu_down_steps") }
    }
    @Published var currentPictureMode: LGPictureMode {
        didSet { UserDefaults.standard.set(currentPictureMode.rawValue, forKey: "lg_tv_current_picture_mode") }
    }
    @Published var autoConfirmEcoDialog: Bool {
        didSet { UserDefaults.standard.set(autoConfirmEcoDialog, forKey: "lg_tv_auto_confirm_eco") }
    }

    @Published private(set) var state: ConnectionState = .disconnected
    @Published private(set) var volume: Int = 5
    @Published private(set) var isMuted: Bool = false
    @Published private(set) var soundOutput: String = "tv_speaker"
    @Published private(set) var modelName: String = "LG webOS TV"
    @Published private(set) var lastStatusMessage: String = "就绪"
    @Published private(set) var isBusy: Bool = false
    @Published private(set) var isPictureSubmenuOpen: Bool = false

    private var session: URLSession
    private var wsTask: URLSessionWebSocketTask?
    private var pointerTask: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var submenuResetTask: Task<Void, Never>?
    private var pendingDeepLinkURL: URL?
    private var reqCounter: Int = 0
    private var pendingContinuations: [String: CheckedContinuation<[String: Any], Error>] = [:]
    private var isRegistering = false

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 30
        self.session = URLSession(configuration: config)

        self.tvIP = UserDefaults.standard.string(forKey: "lg_tv_ip") ?? Self.defaultIP
        self.clientKey = UserDefaults.standard.string(forKey: "lg_tv_client_key") ?? Self.defaultClientKey
        self.menuButtonName = UserDefaults.standard.string(forKey: "lg_tv_menu_button_v2") ?? "MENU"
        let savedDelay = UserDefaults.standard.integer(forKey: "lg_tv_macro_delay_ms_v3")
        self.macroDelayMs = savedDelay > 0 ? savedDelay : 1100

        if UserDefaults.standard.object(forKey: "lg_tv_menu_down_steps") != nil {
            self.menuDownSteps = UserDefaults.standard.integer(forKey: "lg_tv_menu_down_steps")
        } else {
            self.menuDownSteps = 1
        }

        if UserDefaults.standard.object(forKey: "lg_tv_current_picture_mode") != nil,
           let savedMode = LGPictureMode(rawValue: UserDefaults.standard.integer(forKey: "lg_tv_current_picture_mode")) {
            self.currentPictureMode = savedMode
        } else {
            self.currentPictureMode = .standard
        }
        self.autoConfirmEcoDialog = UserDefaults.standard.bool(forKey: "lg_tv_auto_confirm_eco")
    }

    // MARK: - 连接与配对

    func connect() {
        disconnect(silent: true)
        let trimmedIP = tvIP.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedIP.isEmpty else {
            state = .disconnected
            lastStatusMessage = "请先点右上角「设置」填写 LG 电视局域网 IP"
            return
        }
        guard let url = URL(string: "ws://\(trimmedIP):3000") else {
            state = .error("无效 IP")
            return
        }

        state = .connecting
        lastStatusMessage = "正在连接 \(trimmedIP):3000..."

        let task = session.webSocketTask(with: url)
        self.wsTask = task
        task.resume()

        startReceiving(task: task)

        Task {
            do {
                try await sendRegister()
            } catch {
                if self.wsTask === task {
                    self.state = .error(error.localizedDescription)
                    self.lastStatusMessage = "连接失败: \(error.localizedDescription)"
                }
            }
        }
    }

    func disconnect(silent: Bool = false) {
        receiveTask?.cancel()
        receiveTask = nil
        wsTask?.cancel(with: .goingAway, reason: nil)
        wsTask = nil
        pointerTask?.cancel(with: .goingAway, reason: nil)
        pointerTask = nil
        isRegistering = false

        let pending = pendingContinuations
        pendingContinuations.removeAll()
        for (_, cont) in pending {
            cont.resume(throwing: CancellationError())
        }

        if !silent {
            state = .disconnected
            lastStatusMessage = "已断开连接"
        }
    }

    func resetPairing() {
        clientKey = ""
        connect()
    }

    private func sendRegister() async throws {
        isRegistering = true
        let reqId = nextRequestID()
        var payload: [String: Any] = [
            "forcePairing": false,
            "pairingType": "PROMPT",
            "manifest": Self.registerManifest,
        ]
        if !clientKey.isEmpty {
            payload["client-key"] = clientKey
        }
        let msg: [String: Any] = [
            "type": "register",
            "id": reqId,
            "payload": payload,
        ]
        try await sendJSON(msg)
    }

    private func startReceiving(task: URLSessionWebSocketTask) {
        receiveTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let message = try await task.receive()
                    guard let self = self, self.wsTask === task else { return }
                    switch message {
                    case .string(let text):
                        self.handleIncomingText(text)
                    case .data(let data):
                        if let text = String(data: data, encoding: .utf8) {
                            self.handleIncomingText(text)
                        }
                    @unknown default:
                        break
                    }
                } catch {
                    guard let self = self, self.wsTask === task else { return }
                    self.handleDisconnectError(error)
                    return
                }
            }
        }
    }

    private func handleDisconnectError(_ error: Error) {
        wsTask = nil
        pointerTask?.cancel(with: .goingAway, reason: nil)
        pointerTask = nil
        isRegistering = false

        let pending = pendingContinuations
        pendingContinuations.removeAll()
        for (_, cont) in pending {
            cont.resume(throwing: error)
        }

        state = .error("连接已断开")
        lastStatusMessage = "电视连接中断，可点「重连」"
    }

    private func handleIncomingText(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }

        let type = json["type"] as? String ?? ""
        let id = json["id"] as? String ?? ""
        let payload = json["payload"] as? [String: Any] ?? [:]

        if type == "response", (payload["pairingType"] as? String) == "PROMPT" {
            state = .waitingForPairing
            lastStatusMessage = "请用 LG 遥控器在电视上点击「允许」"
            return
        }

        if type == "registered" {
            isRegistering = false
            if let key = payload["client-key"] as? String, !key.isEmpty {
                clientKey = key
            }
            state = .connected
            lastStatusMessage = "已连接 LG 电视"
            Task {
                await self.refreshInitialStatus()
                if let url = self.pendingDeepLinkURL {
                    self.pendingDeepLinkURL = nil
                    try? await Task.sleep(nanoseconds: 180_000_000)
                    await self.executeDeepLink(url)
                }
            }
            return
        }

        if type == "error", isRegistering {
            isRegistering = false
            let errText = json["error"] as? String ?? "配对失败"
            state = .error(errText)
            lastStatusMessage = errText
            return
        }

        if let cont = pendingContinuations.removeValue(forKey: id) {
            cont.resume(returning: json)
        }
    }

    private func refreshInitialStatus() async {
        do {
            let sys = try await request("ssap://system/getSystemInfo")
            if let payload = sys["payload"] as? [String: Any],
               let name = payload["modelName"] as? String {
                modelName = name
            }
        } catch {}

        await refreshVolume()

        do {
            let out = try await request("ssap://com.webos.service.apiadapter/audio/getSoundOutput")
            if let payload = out["payload"] as? [String: Any],
               let output = payload["soundOutput"] as? String {
                soundOutput = output
            }
        } catch {}
    }

    // MARK: - SSAP 请求封装

    private func nextRequestID() -> String {
        reqCounter += 1
        return "tvos_\(reqCounter)"
    }

    private func sendJSON(_ obj: [String: Any]) async throws {
        guard let task = wsTask else {
            throw NSError(domain: "LGWebOS", code: -1, userInfo: [NSLocalizedDescriptionKey: "未连接到电视"])
        }
        let data = try JSONSerialization.data(withJSONObject: obj)
        guard let text = String(data: data, encoding: .utf8) else { return }
        try await task.send(.string(text))
    }

    @discardableResult
    func request(_ uri: String, payload: [String: Any]? = nil) async throws -> [String: Any] {
        if state != .connected {
            connect()
            try await Task.sleep(nanoseconds: 500_000_000)
        }
        let reqId = nextRequestID()
        var msg: [String: Any] = [
            "id": reqId,
            "type": "request",
            "uri": uri,
        ]
        if let payload = payload {
            msg["payload"] = payload
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.pendingContinuations[reqId] = continuation
            Task {
                do {
                    try await self.sendJSON(msg)
                } catch {
                    if let cont = self.pendingContinuations.removeValue(forKey: reqId) {
                        cont.resume(throwing: error)
                    }
                }
            }
        }
    }

    // MARK: - 音量控制

    func refreshVolume() async {
        do {
            let resp = try await request("ssap://audio/getVolume")
            if let payload = resp["payload"] as? [String: Any] {
                if let vol = payload["volume"] as? Int {
                    volume = vol
                }
                if let muted = payload["muted"] as? Bool {
                    isMuted = muted
                }
            }
        } catch {
            lastStatusMessage = "读取音量失败"
        }
    }

    func adjustVolume(delta: Int) async {
        if delta == 1 {
            do {
                _ = try await request("ssap://audio/volumeUp")
                volume = min(100, volume + 1)
                isMuted = false
                lastStatusMessage = "音量 +1 → \(volume)"
                await refreshVolume()
            } catch {
                lastStatusMessage = "调音量失败: \(error.localizedDescription)"
            }
            return
        }
        if delta == -1 {
            do {
                _ = try await request("ssap://audio/volumeDown")
                volume = max(0, volume - 1)
                lastStatusMessage = "音量 -1 → \(volume)"
                await refreshVolume()
            } catch {
                lastStatusMessage = "调音量失败: \(error.localizedDescription)"
            }
            return
        }
        let target = max(0, min(100, volume + delta))
        await setVolume(target)
    }

    func setVolume(_ target: Int) async {
        let clamped = max(0, min(100, target))
        do {
            _ = try await request("ssap://audio/setVolume", payload: ["volume": clamped])
            volume = clamped
            if clamped > 0 { isMuted = false }
            lastStatusMessage = "已将音量设为 \(clamped)"
            await refreshVolume()
        } catch {
            lastStatusMessage = "设置音量失败: \(error.localizedDescription)"
        }
    }

    func toggleMute() async {
        let nextMute = !isMuted
        do {
            _ = try await request("ssap://audio/setMute", payload: ["mute": nextMute])
            isMuted = nextMute
            lastStatusMessage = nextMute ? "已静音" : "已取消静音"
            await refreshVolume()
        } catch {
            lastStatusMessage = "静音切换失败: \(error.localizedDescription)"
        }
    }

    // MARK: - 虚拟遥控通道 (PointerInputSocket)

    private func ensurePointerSocket() async throws -> URLSessionWebSocketTask {
        if let existing = pointerTask, existing.state == .running {
            return existing
        }
        let resp = try await request("ssap://com.webos.service.networkinput/getPointerInputSocket")
        guard let payload = resp["payload"] as? [String: Any],
              let path = payload["socketPath"] as? String,
              let url = URL(string: path) else {
            throw NSError(domain: "LGWebOS", code: -2, userInfo: [NSLocalizedDescriptionKey: "无法获取虚拟遥控通道"])
        }
        let pTask = session.webSocketTask(with: url)
        pTask.resume()
        self.pointerTask = pTask
        return pTask
    }

    func sendRemoteButton(_ name: String) async {
        let upper = name.uppercased()
        await sendPointerPayload("type:button\nname:\(upper)\n\n", status: "已发送遥控键: \(upper)")
        if upper == "EXIT" || upper == "HOME" {
            setSubmenuOpen(false)
        }
    }

    /// webOS 2.0 菜单确认必须用 type:click（对应 LG 动感应遥控器滚轮按下/OK）
    func sendPointerClick() async {
        await sendPointerPayload("type:click\n\n", status: "已发送确认点击 (CLICK)")
    }

    private func sendPointerPayload(_ cmd: String, status: String) async {
        do {
            let pTask = try await ensurePointerSocket()
            try await pTask.send(.string(cmd))
            lastStatusMessage = status
        } catch {
            pointerTask?.cancel(with: .goingAway, reason: nil)
            pointerTask = nil
            do {
                let pTask = try await ensurePointerSocket()
                try await pTask.send(.string(cmd))
                lastStatusMessage = status
            } catch {
                lastStatusMessage = "发送按键失败: \(error.localizedDescription)"
            }
        }
    }

    private func setSubmenuOpen(_ open: Bool) {
        submenuResetTask?.cancel()
        submenuResetTask = nil
        isPictureSubmenuOpen = open
        if open {
            submenuResetTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 20_000_000_000)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self?.isPictureSubmenuOpen = false
                }
            }
        }
    }

    // MARK: - Top Shelf 快捷动作 Deep Link (lgremotetv://action/...)

    func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "lgremotetv" else { return }
        let trimmedIP = tvIP.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedIP.isEmpty else {
            lastStatusMessage = "请先点右上角「设置」填写 LG 电视 IP 后再使用 Top Shelf 快捷操作"
            return
        }

        if state == .connected {
            Task { await executeDeepLink(url) }
        } else {
            pendingDeepLinkURL = url
            lastStatusMessage = "正在连接电视并执行快捷操作..."
            if state != .connecting && state != .waitingForPairing {
                connect()
            }
        }
    }

    private func executeDeepLink(_ url: URL) async {
        // 支持 lgremotetv://action/mute 与 lgremotetv://action/mode/<name>
        let components = url.pathComponents.filter { $0 != "/" }
        guard let first = components.first?.lowercased() else { return }

        switch first {
        case "mute":
            await toggleMute()
        case "volup":
            await adjustVolume(delta: 5)
        case "voldown":
            await adjustVolume(delta: -5)
        case "mode":
            guard components.count >= 2 else { return }
            let modeKey = components[1].lowercased()
            let target: LGPictureMode? = {
                switch modeKey {
                case "vivid": return .vivid
                case "standard": return .standard
                case "eco": return .eco
                case "cinema": return .cinema
                case "sports": return .sports
                case "game": return .game
                case "photo": return .photo
                case "expert1": return .expert1
                case "expert2": return .expert2
                default: return nil
                }
            }()
            if let target = target {
                await switchToPictureMode(target)
            }
        default:
            break
        }
    }

    // MARK: - 画质模式智能路径切换（自动绕过 Eco 弹窗）

    /// 仅校准本地记录的当前画质模式（不向电视发送按键）
    func calibratePictureMode(_ mode: LGPictureMode) {
        currentPictureMode = mode
        lastStatusMessage = "已将当前画质校准为「\(mode.title)」"
    }

    /// 计算从 from 到 to 的最佳移动方向与步数：
    /// 9 项首尾循环；只要起点和终点都不是 Eco，必然存在一条完全不经过 Eco 的路径，优先选该路径避免弹窗！
    private func planPictureModePath(from: LGPictureMode, to: LGPictureMode) -> (direction: String, steps: Int, avoidsEco: Bool) {
        let total = LGPictureMode.allCases.count
        let eco = LGPictureMode.eco.rawValue
        let rightSteps = (to.rawValue - from.rawValue + total) % total
        let leftSteps = (from.rawValue - to.rawValue + total) % total

        func passesThroughEco(start: Int, steps: Int, delta: Int) -> Bool {
            guard steps > 0 else { return false }
            var cur = start
            for _ in 0..<steps {
                cur = (cur + delta + total) % total
                if cur == eco { return true }
            }
            return false
        }

        if autoConfirmEcoDialog && from != .eco && to != .eco {
            let rightHitsEco = passesThroughEco(start: from.rawValue, steps: rightSteps, delta: 1)
            let leftHitsEco = passesThroughEco(start: from.rawValue, steps: leftSteps, delta: -1)
            if !rightHitsEco && leftHitsEco {
                return ("RIGHT", rightSteps, true)
            }
            if !leftHitsEco && rightHitsEco {
                return ("LEFT", leftSteps, true)
            }
        }

        if rightSteps <= leftSteps {
            return ("RIGHT", rightSteps, false)
        } else {
            return ("LEFT", leftSteps, false)
        }
    }

    /// 一键直达指定画质模式（自动绕过 Eco；若起点或终点是 Eco 则自动确认弹窗）
    func switchToPictureMode(_ target: LGPictureMode) async {
        guard !isBusy else { return }
        if target == currentPictureMode {
            lastStatusMessage = "当前已处于「\(target.title)」模式（若不同步可点右上角「校准」）"
            return
        }

        isBusy = true
        defer { isBusy = false }

        let from = currentPictureMode
        let plan = planPictureModePath(from: from, to: target)
        let dirLabel = plan.direction == "RIGHT" ? "右" : "左"
        let ecoNote = plan.avoidsEco ? "，已自动绕开 Eco" : ""
        lastStatusMessage = "正在切换：\(from.title) → \(target.title)（向\(dirLabel) \(plan.steps) 步\(ecoNote)）..."

        let openedHere = !isPictureSubmenuOpen
        if openedHere {
            let menuWaitNs = UInt64(max(500, macroDelayMs)) * 1_000_000
            await sendRemoteButton(menuButtonName)
            try? await Task.sleep(nanoseconds: menuWaitNs)

            for _ in 0..<max(0, menuDownSteps) {
                await sendRemoteButton("DOWN")
                try? await Task.sleep(nanoseconds: 650_000_000)
            }

            await sendPointerClick()
            let submenuSettleNs: UInt64 = (autoConfirmEcoDialog && from == .eco) ? 900_000_000 : 700_000_000
            try? await Task.sleep(nanoseconds: submenuSettleNs)
        }

        let total = LGPictureMode.allCases.count
        let delta = plan.direction == "RIGHT" ? 1 : -1
        var cur = from.rawValue

        for _ in 0..<plan.steps {
            let leavingEco = (cur == LGPictureMode.eco.rawValue)
            let next = (cur + delta + total) % total
            let enteringEco = (next == LGPictureMode.eco.rawValue)

            await sendRemoteButton(plan.direction)

            if autoConfirmEcoDialog && enteringEco {
                try? await Task.sleep(nanoseconds: 750_000_000)
                await sendPointerClick()
                try? await Task.sleep(nanoseconds: 550_000_000)
            } else if autoConfirmEcoDialog && leavingEco {
                try? await Task.sleep(nanoseconds: 850_000_000)
                await sendPointerClick()
                try? await Task.sleep(nanoseconds: 750_000_000)
            } else {
                try? await Task.sleep(nanoseconds: 380_000_000)
            }
            cur = next
        }

        currentPictureMode = target

        if openedHere {
            try? await Task.sleep(nanoseconds: 550_000_000)
            await sendRemoteButton("EXIT")
            setSubmenuOpen(false)
        } else {
            setSubmenuOpen(true)
        }

        lastStatusMessage = "已切换至「\(target.title)」模式（向\(dirLabel) \(plan.steps) 步\(ecoNote)）"
    }

    /// 一步直达画质模式二级菜单（MENU -> 1.1s -> DOWN×N -> 0.65s -> CLICK），之后可直接左右连切
    func openPictureModeSubmenu() async {
        guard !isBusy else { return }
        if isPictureSubmenuOpen {
            lastStatusMessage = "画质二级菜单已展开，直接点「上一/下一」或上方模式即可切换"
            setSubmenuOpen(true)
            return
        }
        isBusy = true
        defer { isBusy = false }

        let menuWaitNs = UInt64(max(500, macroDelayMs)) * 1_000_000
        lastStatusMessage = "正在打开画质二级菜单 (MENU → ↓×\(menuDownSteps) → 点击)..."
        await sendRemoteButton(menuButtonName)
        try? await Task.sleep(nanoseconds: menuWaitNs)

        for _ in 0..<max(0, menuDownSteps) {
            await sendRemoteButton("DOWN")
            try? await Task.sleep(nanoseconds: 650_000_000)
        }

        await sendPointerClick()
        setSubmenuOpen(true)
        lastStatusMessage = "已进入画质二级菜单！可直接点「上一 / 下一」或选目标模式"
    }

    /// 单步切换上一/下一画质（同时更新本地记录并自动处理 Eco 确认窗）
    func stepPictureMode(direction: String) async {
        let total = LGPictureMode.allCases.count
        let delta = direction.uppercased() == "LEFT" ? -1 : 1
        let nextRaw = (currentPictureMode.rawValue + delta + total) % total
        guard let nextMode = LGPictureMode(rawValue: nextRaw) else { return }
        await switchToPictureMode(nextMode)
    }

    /// 打开电视完整设置页面
    func openTVSettings() async {
        do {
            _ = try await request(
                "ssap://system.launcher/launch",
                payload: ["id": "com.palm.app.settings"]
            )
            lastStatusMessage = "已打开电视系统设置"
        } catch {
            lastStatusMessage = "打开设置失败: \(error.localizedDescription)"
        }
    }

    /// 电视右上角弹出测试提示
    func sendToast(_ message: String) async {
        do {
            _ = try await request(
                "ssap://system.notifications/createToast",
                payload: ["message": message]
            )
            lastStatusMessage = "已发送电视提示"
        } catch {
            lastStatusMessage = "发送提示失败: \(error.localizedDescription)"
        }
    }

    // MARK: - webOS 2.0 兼容注册权限清单

    private static let registerManifest: [String: Any] = [
        "manifestVersion": 1,
        "appVersion": "1.1",
        "permissions": [
            "LAUNCH",
            "LAUNCH_WEBAPP",
            "APP_TO_APP",
            "CLOSE",
            "TEST_OPEN",
            "TEST_PROTECTED",
            "CONTROL_AUDIO",
            "CONTROL_DISPLAY",
            "CONTROL_INPUT_JOYSTICK",
            "CONTROL_INPUT_MEDIA_RECORDING",
            "CONTROL_INPUT_MEDIA_PLAYBACK",
            "CONTROL_INPUT_TV",
            "CONTROL_POWER",
            "READ_APP_STATUS",
            "READ_CURRENT_CHANNEL",
            "READ_INPUT_DEVICE_LIST",
            "READ_NETWORK_STATE",
            "READ_RUNNING_APPS",
            "READ_TV_CHANNEL_LIST",
            "WRITE_NOTIFICATION_TOAST",
            "READ_POWER_STATE",
            "READ_COUNTRY_INFO",
            "READ_SETTINGS",
            "CONTROL_TV_SCREEN",
            "CONTROL_TV_STANDBY",
            "CONTROL_TV_POWER",
            "WRITE_SETTINGS",
            "CONTROL_INPUT_TEXT",
            "CONTROL_MOUSE_AND_KEYBOARD",
            "READ_INSTALLED_APPS",
        ],
    ]
}
