import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        AppSettings.registerDefaults()
        // Arka planda konum/önemli değişiklik nedeniyle başlatıldığında SwiftUI sahnesi
        // oluşmadan önce izlemeyi kurmak için burada başlat.
        _ = TripRecorder.shared
        UNUserNotificationCenter.current().delegate = self
        configureAppearance()
        return true
    }

    private func configureAppearance() {
        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = UIColor(red: 0.060, green: 0.080, blue: 0.132, alpha: 1)

        let normalColor = UIColor(white: 0.58, alpha: 1)
        let selectedColor = UIColor(red: 0.28, green: 0.90, blue: 0.67, alpha: 1)

        tab.stackedLayoutAppearance.normal.iconColor = normalColor
        tab.stackedLayoutAppearance.normal.titleTextAttributes = [.foregroundColor: normalColor]
        tab.stackedLayoutAppearance.selected.iconColor = selectedColor
        tab.stackedLayoutAppearance.selected.titleTextAttributes = [.foregroundColor: selectedColor]

        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab
    }

    // MARK: UNUserNotificationCenterDelegate

    /// Uygulama ön plandayken de yolculuk özeti bildirimi görünsün.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    /// Bildirime tıklandığında ilgili yolculuğun özetini açar.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if let raw = userInfo["tripID"] as? String, let id = UUID(uuidString: raw) {
            DispatchQueue.main.async {
                AppModel.shared.openTrip(id: id)
            }
        }
        completionHandler()
    }
}
