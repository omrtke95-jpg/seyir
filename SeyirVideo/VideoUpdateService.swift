import Foundation
import Combine
import UIKit

/// GitHub Releases üzerinde yayınlanan `video-vX.Y.Z` etiketli SeyirVideo sürümünü temsil eder.
struct VideoReleaseInfo: Equatable {
    let version: String
    let notes: String
    let ipaURL: URL
    let releasePageURL: URL
}

/// Uzaktan güncelleme denetleyicisi.
/// - En son sürümü GitHub Releases API'sinden okur (`omrtke95-jpg/seyir`, `video-v*` etiketi).
/// - Yeni sürümü TrollStore'un `apple-magnifier://install?url=<IPA_URL>` adresiyle kurmaya yönlendirir.
/// - TrollStore yoksa/URL şeması açılmazsa sürümün GitHub sayfasını Safari'de açar.
/// Not: iOS, uygulamaların arka planda kendi kendine IPA kurmasına izin vermez; bu yüzden güncelleme
/// kullanıcı onayıyla (TrollStore kurulum ekranı) tamamlanır.
final class VideoUpdateService: ObservableObject {
    static let shared = VideoUpdateService()

    enum State: Equatable {
        case idle
        case checking
        case upToDate(current: String)
        case available(VideoReleaseInfo)
        case failed(String)
    }

    @Published private(set) var state: State = .idle

    private let releasesAPI = URL(string: "https://api.github.com/repos/omrtke95-jpg/seyir/releases/latest")!
    private let tagPrefix = "video-v"
    private let assetName = "SeyirVideo.ipa"

    private init() {}

    var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.0.0"
    }

    /// En son sürümü denetler. `silent` true ise arka plandaki otomatik kontrolde hata durumu gösterilmez.
    func check(silent: Bool = false) {
        if case .checking = state { return }
        if !silent { state = .checking }

        var request = URLRequest(url: releasesAPI, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("SeyirVideo/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: request) { [weak self] data, _, error in
            let outcome = VideoUpdateService.evaluate(data: data, error: error)
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let release = outcome.release {
                    if VideoUpdateService.isNewer(release.version, than: self.currentVersion) {
                        self.state = .available(release)
                    } else {
                        self.state = .upToDate(current: self.currentVersion)
                    }
                } else if !silent {
                    self.state = .failed(outcome.message ?? "Güncelleme denetlenemedi.")
                }
            }
        }.resume()
    }

    /// Yeni IPA'yı TrollStore ile kurar; TrollStore URL şeması yoksa GitHub sürüm sayfasını açar.
    /// Dönüş değeri `true` ise TrollStore doğrudan açılmıştır.
    @discardableResult
    func install(_ release: VideoReleaseInfo) -> Bool {
        var components = URLComponents()
        components.scheme = "apple-magnifier"
        components.host = "install"
        components.queryItems = [URLQueryItem(name: "url", value: release.ipaURL.absoluteString)]

        if let trollURL = components.url, UIApplication.shared.canOpenURL(trollURL) {
            UIApplication.shared.open(trollURL, options: [:], completionHandler: nil)
            return true
        }

        UIApplication.shared.open(release.releasePageURL, options: [:], completionHandler: nil)
        return false
    }

    // MARK: Ayrıştırma

    private struct GitHubRelease: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: String
        }

        let tag_name: String
        let body: String?
        let html_url: String
        let assets: [Asset]
    }

    private static func evaluate(data: Data?, error: Error?) -> (release: VideoReleaseInfo?, message: String?) {
        if error != nil {
            return (nil, "Güncelleme sunucusuna ulaşılamadı. İnternet bağlantınızı kontrol edip tekrar deneyin.")
        }
        guard let data = data, let release = try? JSONDecoder().decode(GitHubRelease.self, from: data) else {
            return (nil, "Sürüm bilgisi okunamadı.")
        }
        guard release.tag_name.hasPrefix("video-v") else {
            return (nil, "Henüz yayınlanmış bir Seyir Video sürümü bulunmuyor.")
        }

        let version = String(release.tag_name.dropFirst("video-v".count))
        guard let asset = release.assets.first(where: { $0.name == "SeyirVideo.ipa" }),
              let ipaURL = URL(string: asset.browser_download_url),
              ipaURL.scheme?.lowercased() == "https",
              let pageURL = URL(string: release.html_url),
              pageURL.scheme?.lowercased() == "https" else {
            return (nil, "Yeni sürüm paketi bulunamadı.")
        }

        let notes = (release.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let info = VideoReleaseInfo(
            version: version,
            notes: notes.isEmpty ? "Hata düzeltmeleri ve iyileştirmeler." : notes,
            ipaURL: ipaURL,
            releasePageURL: pageURL
        )
        return (info, nil)
    }

    private static func isNewer(_ latest: String, than current: String) -> Bool {
        latest.compare(current, options: .numeric) == .orderedDescending
    }
}
