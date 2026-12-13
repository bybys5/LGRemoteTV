import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var tv: LGWebOSClient
    @Environment(\.dismiss) private var dismiss

    @State private var ipInput: String = ""
    private let delayOptions = [700, 900, 1100, 1300, 1600]
    private let downStepOptions = [0, 1, 2, 3]

    var body: some View {
        NavigationStack {
            Form {
                Section("LG 电视连接") {
                    TextField("电视局域网 IP", text: $ipInput)
                    Button("保存 IP 并重新连接") {
                        tv.tvIP = ipInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        tv.connect()
                        dismiss()
                    }
                    Button("清除配对凭证并重新配对") {
                        tv.resetPairing()
                        dismiss()
                    }
                }

                Section("画质模式宏参数（针对 55UF7710 webOS 2.0）") {
                    Picker("快捷菜单按键", selection: $tv.menuButtonName) {
                        Text("MENU（实测有效）").tag("MENU")
                        Text("QMENU（备用）").tag("QMENU")
                    }
                    Picker("打开菜单后按「下键」次数", selection: $tv.menuDownSteps) {
                        ForEach(downStepOptions, id: \.self) { count in
                            Text("按 \(count) 次向下").tag(count)
                        }
                    }
                    Picker("呼出菜单等待时间", selection: $tv.macroDelayMs) {
                        ForEach(delayOptions, id: \.self) { ms in
                            Text("\(ms) ms").tag(ms)
                        }
                    }
                }

                Section("说明") {
                    Text("宏顺序：MENU → 等待 → 按 N 次向下 → 确认进二级菜单 → 左右切换 → 退出。如果按 1 次向下未停在画质项，可在此改为 2 次。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("电视连接与宏设置")
            .onAppear {
                ipInput = tv.tvIP
            }
        }
    }
}
