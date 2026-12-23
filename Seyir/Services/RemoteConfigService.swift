import Foundation
import Combine

// MARK: - Model

struct QuickLink: Codable, Hashable, Identifiable {
    var title: String
    var url: String

    var id: String { "\(title)|\(url)" }

    var resolvedURL: URL? {
        guard let url = URL(string: url), let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http", url.host != nil else { return nil }
        return url
    }
}

/// Uzaktan yönetilen yapılandırma. Eksik alanlar varsayılanlarla tamamlanır;
/// yeni alanlar eklendiğinde eski istemciler bozulmaz.
struct RemoteConfig: Codable, Equatable {
    var configVersion: Int
    var latestVersion: String?
    var minSupportedVersion: String?
    var updateMessage: String?
    var appStoreURL: String?
    var announcement: String?
    var announcementID: String?
    var browserEnabled: Bool
    var carPlayRecordingEnabled: Bool
    var browserQuickLinks: [QuickLink]
    var weeklyGoalKm: Double?

    static let defaultQuickLinks: [QuickLink] = [
        QuickLink(title: "Vikipedi", url: "https://tr.m.wikipedia.org"),
        QuickLink(title: "Hava Durumu", url: "https://www.mgm.gov.tr"),
        QuickLink(title: "Trafik Durumu", url: "https://www.google.com/maps/@39.0,35.0,6z/data=!5m1!1e1"),
        QuickLink(title: "Hacker News", url: "https://news.ycombinator.com"),
        QuickLink(title: "Sözlük", url: "https://sozluk.gov.tr")
    ]

    static let fallback = RemoteConfig(
        configVersion: 1,
        latestVersion: "1.0.0",
        minSupportedVersion: nil,
        updateMessage: nil,
        appStoreURL: nil,
        announcement: nil,
        announcementID: nil,
        browserEnabled: true,
        carPlayRecordingEnabled: true,
        browserQuickLinks: defaultQuickLinks,
        weeklyGoalKm: 150
    )

    init(
        configVersion: Int = 1,
        latestVersion: String? = nil,
        minSupportedVersion: String? = nil,
        updateMessage: String? = nil,
        appStoreURL: String? = nil,
        announcement: String? = nil,
        announcementID: String? = nil,
        browserEnabled: Bool = true,
        carPlayRecordingEnabled: Bool = true,
        browserQuickLinks: [QuickLink] = RemoteConfig.defaultQuickLinks,
        weeklyGoalKm: Double? = nil
    ) {
        self.configVersion = configVersion
        self.latestVersion = latestVersion
        self.minSupportedVersion = minSupportedVersion
        self.updateMessage = updateMessage
        self.appStoreURL = appStoreURL
        self.announcement = announcement
        self.announcementID = announcementID
        self.browserEnabled = browserEnabled
        self.carPlayRecordingEnabled = carPlayRecordingEnabled
        self.browserQuickLinks = browserQuickLinks
        self.weeklyGoalKm = weeklyGoalKm
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        configVersion = try c.decodeIfPresent(Int.self, forKey: .configVersion) ?? 1
        latestVersion = try c.decodeIfPresent(String.self, forKey: .latestVersion)
        minSupportedVersion = try c.decodeIfPresent(String.self, forKey: .minSupportedVersion)
        updateMessage = try c.decodeIfPresent(String.self, forKey: .updateMessage)
        appStoreURL = try c.decodeIfPresent(String.self, forKey: .appStoreURL)
        announcement = try c.decodeIfPresent(String.self, forKey: .announcement)
        announcementID = try c.decodeIfPresent(String.self, forKey: .announcementID)
        browserEnabled = try c.decodeIfPresent(Bool.self, forKey: .browserEnabled) ?? true
        carPlayRecordingEnabled = try c.decodeIfPresent(Bool.self, forKey: .carPlayRecordingEnabled) ?? true
        browserQuickLinks = try c.decodeIfPresent([QuickLink].self, forKey: .browserQuickLinks) ?? RemoteConfig.defaultQuickLinks
        weeklyGoalKm = try c.decodeIfPresent(Double.self, forKey: .weeklyGoalKm)
    }

    func sanitized() -> RemoteConfig {
        var copy = self
        copy.configVersion = max(0, configVersion)
        let links = browserQuickLinks.filter { $0.resolvedURL != nil && !$0.title.trimmingCharacters(in: .whitespaces).isEmpty }
        copy.browserQuickLinks = Array(links.prefix(8))
        if let goal = copy.weeklyGoalKm, goal <= 0 || goal > 100_000 { copy.weeklyGoalKm = nil }
        if let urlString = copy.appStoreURL, URL(string: urlString) == nil { copy.appStoreURL = nil }
        return copy
    }

    // MARK: Sürüm karşılaştırma

    func isUpdateAvailable(currentVersion: String = AppInfo.version) -> Bool {
        guard let latest = latestVersion?.trimmingCharacters(in: .whitespaces), !latest.isEmpty else { return false }
        return latest.compare(currentVersion, options: .numeric) == .orderedDescending
    }

    func isUpdateRequired(currentVersion: String = AppInfo.version) -> Bool {
        guard let minimum = minSupportedVersion?.trimmingCharacters(in: .whitespaces), !minimum.isEmpty else { return false }
        return currentVersion.compare(minimum, options: .numeric) == .orderedAscending
    }

    var appStoreLink: URL? {
        guard let raw = appStoreURL?.trimmingCharacters(in: .whitespaces), !raw.isEmpty,
              let url = URL(string: raw), let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" || scheme == "itms-apps" else { return nil }
        return url
    }
}

// MARK: - Servis

enum RemoteConfigError: LocalizedError {
    case invalidResponse
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "Sunucu yanıtı geçersiz."
        case .http(let code): return "Sunucu \(code) koduyla yanıt verdi."
        }
    }
}

final class RemoteConfigService: ObservableObject {
    static let shared = RemoteConfigService()

    @Published private(set) var config: RemoteConfig = .fallback
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var source: String = "Yerleşik"
    @Published private(set) var isRefreshing = false
    @Published private(set) var lastError: String?
    @Published var configURLString: String {
        didSet {
            guard oldValue != configURLString else { return }
            UserDefaults.standard.set(configURLString, forKey: SettingsKeys.remoteConfigURL)
        }
    }

    private let defaults = UserDefaults.standard
    private var lastAttempt: Date?

    private init() {
        AppSettings.registerDefaults()
        configURLString = UserDefaults.standard.string(forKey: SettingsKeys.remoteConfigURL) ?? ""
        loadCachedOrBundled()
    }

    // MARK: Adres çözümleme

    /// Kullanıcının girdiği adres; boşsa Info.plist'teki REMOTE_CONFIG_URL.
    var resolvedURL: URL? {
        let typed = configURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        let plistValue = (Bundle.main.object(forInfoDictionaryKey: "REMOTE_CONFIG_URL") as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let raw = typed.isEmpty ? plistValue : typed
        guard !raw.isEmpty, let url = URL(string: raw), let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http", url.host != nil else { return nil }
        return url
    }

    var hasRemoteSource: Bool { resolvedURL != nil }

    // MARK: Güncelleme

    /// Ön planda / açılışta: son denemeden bu yana `maxAge` saniye geçtiyse uzaktan çeker.
    func refreshIfStale(maxAge: TimeInterval = 600) {
        guard resolvedURL != nil else { return }
        if let lastAttempt, Date().timeIntervalSince(lastAttempt) < maxAge { return }
        Task { @MainActor in
            await self.refresh()
        }
    }

    @MainActor
    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        lastError = nil
        lastAttempt = Date()
        defer { isRefreshing = false }

        guard let url = resolvedURL else {
            loadBundled()
            lastError = nil
            return
        }

        do {
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 15)
            request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw RemoteConfigError.invalidResponse }
            guard (200..<300).contains(http.statusCode) else { throw RemoteConfigError.http(http.statusCode) }
            let decoded = try JSONDecoder().decode(RemoteConfig.self, from: data).sanitized()
            apply(decoded, source: url.host ?? "Uzak sunucu", updated: Date())
            cache(decoded)
        } catch {
            lastError = "Güncelleme alınamadı: \(error.localizedDescription)"
            if config.configVersion == 0 { loadBundled() }
        }
    }

    // MARK: Duyuru

    /// Kapatılmamış güncel duyuru metni.
    var activeAnnouncement: String? {
        guard let text = config.announcement?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        let id = announcementIdentifier(for: config)
        return defaults.string(forKey: SettingsKeys.dismissedAnnouncementID) == id ? nil : text
    }

    func dismissActiveAnnouncement() {
        let id = announcementIdentifier(for: config)
        defaults.set(id, forKey: SettingsKeys.dismissedAnnouncementID)
        objectWillChange.send()
    }

    private func announcementIdentifier(for config: RemoteConfig) -> String {
        if let id = config.announcementID, !id.isEmpty { return id }
        return "\(config.configVersion)-\(config.announcement ?? "")"
    }

    // MARK: Önbellek / yerleşik

    private func loadCachedOrBundled() {
        if let data = defaults.data(forKey: SettingsKeys.remoteConfigCache),
           let decoded = try? JSONDecoder().decode(RemoteConfig.self, from: data) {
            config = decoded.sanitized()
            lastUpdated = defaults.object(forKey: SettingsKeys.remoteConfigLastUpdated) as? Date
            source = "Önbellek"
            return
        }
        loadBundled()
    }

    private func loadBundled() {
        guard let url = Bundle.main.url(forResource: "remote-config", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(RemoteConfig.self, from: data) else {
            config = .fallback
            source = "Yerleşik"
            lastUpdated = nil
            return
        }
        config = decoded.sanitized()
        source = "Yerleşik"
        lastUpdated = nil
    }

    private func apply(_ newConfig: RemoteConfig, source: String, updated: Date) {
        config = newConfig
        self.source = source
        lastUpdated = updated
    }

    private func cache(_ config: RemoteConfig) {
        if let data = try? JSONEncoder().encode(config) {
            defaults.set(data, forKey: SettingsKeys.remoteConfigCache)
            defaults.set(Date(), forKey: SettingsKeys.remoteConfigLastUpdated)
        }
    }
}
