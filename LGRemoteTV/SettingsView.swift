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
                    Toggle("自动处理 Eco 确认弹窗", isOn: $tv.autoConfirmEcoDialog)
                }

                Section("说明") {
                    Text("默认走最短循环路径切换画质；仅当你的 LG 电视进出 Eco 仍会弹出确认窗口时，才需要开启「自动处理 Eco 确认弹窗」。")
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
