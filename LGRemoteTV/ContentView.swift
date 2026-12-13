import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var tv: LGWebOSClient
    @State private var showSettings = false
    @State private var showAllModes = false

    private let volumePresets = [0, 5, 10, 15, 22, 30]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.08, blue: 0.13),
                    Color(red: 0.03, green: 0.04, blue: 0.07),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 32) {
                headerBar

                HStack(alignment: .top, spacing: 44) {
                    volumeCard
                        .frame(maxWidth: .infinity)

                    pictureModeCard
                        .frame(maxWidth: .infinity)
                }

                statusFooter
            }
            .padding(.horizontal, 72)
            .padding(.vertical, 44)
        }
        .onPlayPauseCommand {
            Task { await tv.toggleMute() }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(tv)
        }
        .fullScreenCover(isPresented: $showAllModes) {
            PictureModeSheetView()
                .environmentObject(tv)
        }
    }

    // MARK: - 顶部状态栏

    private var headerBar: some View {
        HStack(spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text("LG 电视局域网遥控")
                    .font(.system(size: 42, weight: .bold))
                Text("\(tv.modelName)  ·  \(tv.tvIP.isEmpty ? "请先设置电视 IP" : tv.tvIP)  ·  无红外直控")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            statusPill

            Button {
                tv.connect()
            } label: {
                Label("重连", systemImage: "arrow.clockwise")
                    .font(.headline)
                    .padding(.horizontal, 10)
            }

            Button {
                showSettings = true
            } label: {
                Label("设置", systemImage: "gearshape.fill")
                    .font(.headline)
                    .padding(.horizontal, 10)
            }
        }
    }

    private var statusPill: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(statusColor)
                .frame(width: 14, height: 14)
            Text(tv.state.label)
                .font(.headline)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
        .background(Color.white.opacity(0.08), in: Capsule())
    }

    private var statusColor: Color {
        switch tv.state {
        case .connected: return .green
        case .connecting, .waitingForPairing: return .orange
        case .disconnected: return .gray
        case .error: return .red
        }
    }

    // MARK: - 左侧：音量控制卡片

    private var volumeCard: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack {
                Label("音量控制", systemImage: tv.isMuted ? "speaker.slash.fill" : "speaker.wave.3.fill")
                    .font(.title3.bold())
                Spacer()
                Text(tv.soundOutput == "tv_speaker" ? "内置扬声器" : tv.soundOutput)
                    .font(.caption)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.1), in: Capsule())
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 18) {
                Text(tv.isMuted ? "静音" : "\(tv.volume)")
                    .font(.system(size: 92, weight: .bold, design: .rounded))
                    .foregroundStyle(tv.isMuted ? .orange : .white)
                    .contentTransition(.numericText())

                if !tv.isMuted {
                    Text("/ 100")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    Task { await tv.refreshVolume() }
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                }
            }

            HStack(spacing: 16) {
                volumeStepButton("-5", systemImage: "backward.fill") {
                    await tv.adjustVolume(delta: -5)
                }
                volumeStepButton("-1", systemImage: "minus") {
                    await tv.adjustVolume(delta: -1)
                }
                volumeStepButton(tv.isMuted ? "恢复" : "静音", systemImage: tv.isMuted ? "speaker.wave.2.fill" : "speaker.slash.fill") {
                    await tv.toggleMute()
                }
                volumeStepButton("+1", systemImage: "plus") {
                    await tv.adjustVolume(delta: 1)
                }
                volumeStepButton("+5", systemImage: "forward.fill") {
                    await tv.adjustVolume(delta: 5)
                }
            }

            VStack(alignment: .leading, spacing: 14) {
                Text("快捷音量档位（按 Play/Pause 键可快速静音）")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 16) {
                    ForEach(volumePresets, id: \.self) { level in
                        Button {
                            Task { await tv.setVolume(level) }
                        } label: {
                            Text(level == 0 ? "静音 (0)" : "音量 \(level)")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                    }
                }
            }
        }
        .padding(34)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func volumeStepButton(
        _ title: String,
        systemImage: String,
        action: @escaping () async -> Void
    ) -> some View {
        Button {
            Task { await action() }
        } label: {
            VStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.title3)
                Text(title)
                    .font(.callout.bold())
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
        }
    }

    // MARK: - 右侧：一键画质直达（自动绕开 Eco 弹窗）

    private var pictureModeCard: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 12) {
                Label("一键画质切换", systemImage: "sparkles.tv.fill")
                    .font(.title3.bold())
                    .lineLimit(1)

                Spacer()

                Text("当前: \(tv.currentPictureMode.title)")
                    .font(.callout.bold())
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .background(Color.teal.opacity(0.24), in: Capsule())
                    .foregroundStyle(.mint)
            }

            // 6 个常用画质一键直达（自动选不经过 Eco 的循环方向）
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3), spacing: 16) {
                ForEach(LGPictureMode.featured) { mode in
                    let isCurrent = (mode == tv.currentPictureMode)
                    Button {
                        Task { await tv.switchToPictureMode(mode) }
                    } label: {
                        VStack(spacing: 10) {
                            Image(systemName: mode.symbol)
                                .font(.title2)
                                .foregroundStyle(isCurrent ? .mint : .primary)
                            Text(mode.title)
                                .font(.headline)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .disabled(tv.isBusy)
                }
            }

            Text(tv.autoConfirmEcoDialog ? "已开启 Eco 弹窗避让与自动确认（可在设置中关闭）" : "自动计算最短循环路径一键切换（若电视有 Eco 确认窗可在设置开启）")
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider()
                .overlay(Color.white.opacity(0.12))

            // 辅助控制栏：单步切换 / 展开菜单 / 全部模式与校准 / 退出菜单
            HStack(spacing: 14) {
                Button {
                    Task { await tv.stepPictureMode(direction: "LEFT") }
                } label: {
                    Label("上一", systemImage: "chevron.left")
                        .font(.callout.bold())
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .disabled(tv.isBusy)

                Button {
                    Task { await tv.stepPictureMode(direction: "RIGHT") }
                } label: {
                    Label("下一", systemImage: "chevron.right")
                        .font(.callout.bold())
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .disabled(tv.isBusy)

                Button {
                    showAllModes = true
                } label: {
                    Label("校准", systemImage: "checklist")
                        .font(.callout.bold())
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
            }

            HStack(spacing: 14) {
                Button {
                    Task { await tv.openPictureModeSubmenu() }
                } label: {
                    Label("直达画质菜单", systemImage: "slider.horizontal.3")
                        .font(.callout.bold())
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .disabled(tv.isBusy)

                Button {
                    Task { await tv.sendRemoteButton("EXIT") }
                } label: {
                    Label("退出菜单", systemImage: "xmark.circle")
                        .font(.callout.bold())
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
            }
        }
        .padding(34)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    // MARK: - 底部状态提示

    private var statusFooter: some View {
        HStack {
            Image(systemName: tv.isBusy ? "hourglass" : "info.circle")
                .foregroundStyle(.secondary)
            Text(tv.lastStatusMessage)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            Text(tv.tvIP.isEmpty ? "webOS SSAP · 请在设置中填写电视 IP" : "webOS SSAP · ws://\(tv.tvIP):3000")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 8)
    }
}

/// 画质校准 + 扩展画质（Eco/照片/专家2）+ 备用虚拟遥控弹窗
struct PictureModeSheetView: View {
    @EnvironmentObject private var tv: LGWebOSClient
    @Environment(\.dismiss) private var dismiss

    private let extraModes: [LGPictureMode] = [.vivid, .photo, .expert2]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.07, green: 0.09, blue: 0.15),
                    Color(red: 0.03, green: 0.04, blue: 0.08),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 32) {
                // 顶部标题栏
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("画质校准与更多控制")
                            .font(.system(size: 38, weight: .bold))
                        Text("当前记录：\(tv.currentPictureMode.title)（点左侧任一模式可无感校准，不发按键）")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Label("返回主界面", systemImage: "xmark")
                            .font(.headline)
                            .padding(.horizontal, 12)
                    }
                }

                HStack(alignment: .top, spacing: 40) {
                    // 左侧：9 档画质校准（不发按键）
                    VStack(alignment: .leading, spacing: 22) {
                        Label("校准当前画质（不发按键）", systemImage: "checkmark.circle.fill")
                            .font(.title3.bold())

                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 3),
                            spacing: 18
                        ) {
                            ForEach(LGPictureMode.allCases) { mode in
                                let isCurrent = (mode == tv.currentPictureMode)
                                Button {
                                    tv.calibratePictureMode(mode)
                                    dismiss()
                                } label: {
                                    VStack(spacing: 8) {
                                        Image(systemName: mode.symbol)
                                            .font(.title3)
                                            .foregroundStyle(isCurrent ? .mint : .primary)
                                        Text(isCurrent ? "✓ \(mode.title)" : mode.title)
                                            .font(.headline)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                }
                            }
                        }

                        Text("若曾用 LG 原装遥控器切换过画质，在这里选一下电视当前实际所处模式即可重新对齐。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(32)
                    .frame(maxWidth: .infinity)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 26, style: .continuous))

                    // 右侧：其余 3 个画质直达 + 备用虚拟 LG 遥控器
                    VStack(alignment: .leading, spacing: 22) {
                        Label("切换其他画质", systemImage: "sparkles")
                            .font(.title3.bold())

                        HStack(spacing: 14) {
                            ForEach(extraModes) { mode in
                                Button {
                                    dismiss()
                                    Task { await tv.switchToPictureMode(mode) }
                                } label: {
                                    VStack(spacing: 6) {
                                        Image(systemName: mode.symbol)
                                            .font(.callout)
                                        Text(mode.title)
                                            .font(.headline)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                }
                                .disabled(tv.isBusy)
                            }
                        }

                        Divider()
                            .overlay(Color.white.opacity(0.12))

                        Label("备用虚拟 LG 遥控器", systemImage: "av.remote.fill")
                            .font(.headline)

                        VStack(spacing: 12) {
                            Button {
                                Task { await tv.sendRemoteButton("UP") }
                            } label: {
                                Image(systemName: "chevron.up").frame(width: 84, height: 34)
                            }

                            HStack(spacing: 12) {
                                Button {
                                    Task { await tv.sendRemoteButton("LEFT") }
                                } label: {
                                    Image(systemName: "chevron.left").frame(width: 84, height: 34)
                                }
                                Button {
                                    Task { await tv.sendPointerClick() }
                                } label: {
                                    Text("确认").font(.callout.bold()).frame(width: 96, height: 34)
                                }
                                Button {
                                    Task { await tv.sendRemoteButton("RIGHT") }
                                } label: {
                                    Image(systemName: "chevron.right").frame(width: 84, height: 34)
                                }
                            }

                            Button {
                                Task { await tv.sendRemoteButton("DOWN") }
                            } label: {
                                Image(systemName: "chevron.down").frame(width: 84, height: 34)
                            }
                        }
                        .frame(maxWidth: .infinity)

                        HStack(spacing: 12) {
                            Button {
                                Task { await tv.sendRemoteButton("MENU") }
                            } label: {
                                Text("MENU").font(.callout.bold()).frame(maxWidth: .infinity)
                            }
                            Button {
                                Task { await tv.sendRemoteButton("BACK") }
                            } label: {
                                Text("返回").font(.callout.bold()).frame(maxWidth: .infinity)
                            }
                            Button {
                                Task { await tv.sendRemoteButton("EXIT") }
                            } label: {
                                Text("退出").font(.callout.bold()).frame(maxWidth: .infinity)
                            }
                        }
                    }
                    .padding(32)
                    .frame(maxWidth: .infinity)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 72)
            .padding(.vertical, 48)
        }
    }
}
