import Foundation

enum SettingsKeys {
    static let autoRecordCarPlay = "settings.autoRecordCarPlay"
    static let notifyOnTripEnd = "settings.notifyOnTripEnd"
    static let speedColoredRoute = "settings.speedColoredRoute"
    static let distanceFilter = "settings.distanceFilter"
    static let remoteConfigURL = "settings.remoteConfigURL"
    static let hasOnboarded = "settings.hasOnboarded"
    static let remoteConfigCache = "remoteConfig.cache"
    static let remoteConfigLastUpdated = "remoteConfig.lastUpdated"
    static let dismissedAnnouncementID = "remoteConfig.dismissedAnnouncementID"
}

enum AppSettings {
    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            SettingsKeys.autoRecordCarPlay: true,
            SettingsKeys.notifyOnTripEnd: true,
            SettingsKeys.speedColoredRoute: true,
            SettingsKeys.distanceFilter: 10.0,
            SettingsKeys.hasOnboarded: false
        ])
    }

    static var autoRecordCarPlay: Bool {
        UserDefaults.standard.bool(forKey: SettingsKeys.autoRecordCarPlay)
    }

    static var notifyOnTripEnd: Bool {
        UserDefaults.standard.bool(forKey: SettingsKeys.notifyOnTripEnd)
    }

    static var speedColoredRoute: Bool {
        UserDefaults.standard.bool(forKey: SettingsKeys.speedColoredRoute)
    }

    /// Metre cinsinden minimum konum güncelleme mesafesi.
    static var distanceFilter: Double {
        let value = UserDefaults.standard.double(forKey: SettingsKeys.distanceFilter)
        return value > 0 ? value : 10
    }
}

enum AppInfo {
    static var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    static var build: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "1"
    }

    static var displayName: String {
        (Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String) ?? "Seyir"
    }

    static var bundleID: String {
        Bundle.main.bundleIdentifier ?? "com.omer.seyir"
    }
}
