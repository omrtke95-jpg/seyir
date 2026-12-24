import SwiftUI

@main
struct SeyirApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @StateObject private var store = TripStore.shared
    @StateObject private var recorder = TripRecorder.shared
    @StateObject private var appModel = AppModel.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(recorder)
                .environmentObject(appModel)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
                .onOpenURL { url in
                    AppModel.shared.handle(url: url)
                }
        }
    }
}
