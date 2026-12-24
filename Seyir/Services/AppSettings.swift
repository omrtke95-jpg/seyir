import Foundation

enum SettingsKeys {
    static let autoDetectDrives = "settings.autoDetectDrives"
    static let energyConsumptionPer100 = "settings.energyConsumptionPer100"
    static let energyUnitPrice = "settings.energyUnitPrice"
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
            SettingsKeys.autoDetectDrives: true,
            SettingsKeys.energyConsumptionPer100: 17.0,
            SettingsKeys.energyUnitPrice: 0.0,
            SettingsKeys.notifyOnTripEnd: true,
            SettingsKeys.speedColoredRoute: true,
            SettingsKeys.distanceFilter: 10.0,
            SettingsKeys.hasOnboarded: false
        ])
    }

    /// Araç hareket edince (~18 km/sa üstü) yolculuğu otomatik başlatma.
    static var autoDetectDrives: Bool {
        UserDefaults.standard.bool(forKey: SettingsKeys.autoDetectDrives)
    }

    /// Elektrikli araç tüketimi (kWh / 100 km). Varsayılan 17.
    static var energyConsumptionPer100: Double {
        let value = UserDefaults.standard.double(forKey: SettingsKeys.energyConsumptionPer100)
        return value > 0 ? value : 17.0
    }

    /// Elektrik birim fiyatı (TL / kWh). Ayarlarda girilene kadar 0'dır.
    static var energyUnitPrice: Double {
        max(0, UserDefaults.standard.double(forKey: SettingsKeys.energyUnitPrice))
    }

    /// Mesafeye göre tahmini enerji (kWh).
    static func energyKWh(distanceMeters: Double) -> Double {
        max(0, distanceMeters) / 1000.0 * energyConsumptionPer100 / 100.0
    }

    /// Mesafeye göre tahmini yolculuk ücreti (TL).
    static func energyCost(distanceMeters: Double) -> Double {
        energyKWh(distanceMeters: distanceMeters) * energyUnitPrice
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
