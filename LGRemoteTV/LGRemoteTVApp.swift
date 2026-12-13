import SwiftUI

@main
struct LGRemoteTVApp: App {
    @StateObject private var tv = LGWebOSClient()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(tv)
                .onAppear {
                    tv.connect()
                }
                .onOpenURL { url in
                    tv.handleDeepLink(url)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        if tv.state != .connected && tv.state != .connecting {
                            tv.connect()
                        } else {
                            Task { await tv.refreshVolume() }
                        }
                    }
                }
        }
    }
}
