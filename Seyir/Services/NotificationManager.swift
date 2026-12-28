import Foundation
import UserNotifications

final class NotificationManager {
    static let shared = NotificationManager()

    private init() {}

    func requestAuthorization(completion: ((Bool) -> Void)? = nil) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                completion?(granted)
            }
        }
    }

    func authorizationStatus(completion: @escaping (UNAuthorizationStatus) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                completion(settings.authorizationStatus)
            }
        }
    }

    /// Otomatik algılamayla yolculuk başladığında haber verir.
    func notifyTripStarted(_ trip: Trip) {
        guard AppSettings.notifyOnTripStart else { return }

        let content = UNMutableNotificationContent()
        content.title = "Yolculuk başladı 🚗"
        content.body = "Otomatik algılama kaydı başlattı • \(Formatters.time(trip.startedAt))"
        content.sound = .default
        content.categoryIdentifier = "SEYIR_TRIP_STARTED"

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1.0, repeats: false)
        let request = UNNotificationRequest(
            identifier: "trip-start-\(trip.id.uuidString)",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                print("[Seyir] Başlangıç bildirimi eklenemedi: \(error.localizedDescription)")
            }
        }
    }

    /// Yolculuk tamamlandığında özet bildirimi oluşturur.
    func notifyTripFinished(_ trip: Trip) {
        guard AppSettings.notifyOnTripEnd else { return }

        let content = UNMutableNotificationContent()
        content.title = "Yolculuk tamamlandı 🚗"
        content.body = "\(Formatters.km(trip.distanceMeters)) • \(Formatters.shortDuration(trip.duration)) • ort. \(Formatters.speed(trip.averageSpeedKMH))"
        content.sound = .default
        content.categoryIdentifier = "SEYIR_TRIP_FINISHED"
        content.userInfo = ["tripID": trip.id.uuidString]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1.0, repeats: false)
        let request = UNNotificationRequest(
            identifier: "trip-\(trip.id.uuidString)",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                print("[Seyir] Bildirim eklenemedi: \(error.localizedDescription)")
            }
        }
    }
}
