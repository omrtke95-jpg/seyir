import SwiftUI

@main
struct SeyirApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var store = TripStore.shared
    @StateObject private var recorder = TripRecorder.shared
    @StateObject private var config = RemoteConfigService.shared
    @StateObject private var appModel = AppModel.shared
    @StateObject private var carPlay = CarPlaySession.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(recorder)
                .environmentObject(config)
                .environmentObject(appModel)
                .environmentObject(carPlay)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
                .onOpenURL { url in
                    AppModel.shared.handle(url: url)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        RemoteConfigService.shared.refreshIfStale()
                    }
                }
        }
    }
}
