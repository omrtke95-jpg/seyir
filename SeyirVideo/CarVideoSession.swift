import Foundation
import Combine

/// Telefon arayüzü ile CarPlay ekranı arasındaki köprü.
/// CarPlay sahnesi açıkken telefon ekranından veya `seyirvideo://` bağlantısından adres açar.
final class CarVideoSession: ObservableObject {
    static let shared = CarVideoSession()

    @Published private(set) var isCarPlayActive = false
    @Published private(set) var currentURLString: String?
    @Published private(set) var lastRequestedInput: String?

    private weak var controller: VideoCarPlayController?
    private var pendingOpen: URL?

    private init() {}

    // MARK: CarPlay sahnesi

    func register(controller: VideoCarPlayController) {
        self.controller = controller
        if let pending = pendingOpen {
            pendingOpen = nil
            controller.load(url: pending)
        }
    }

    func unregister(controller: VideoCarPlayController) {
        if self.controller === controller {
            self.controller = nil
        }
    }

    func setActive(_ active: Bool) {
        if isCarPlayActive != active {
            isCarPlayActive = active
        }
    }

    func updateCurrentURL(_ url: URL?) {
        currentURLString = url?.absoluteString
    }

    // MARK: Adres açma

    /// Yalnızca http/https adreslerini kabul eder.
    func open(url: URL) {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return }
        lastRequestedInput = url.absoluteString
        if let controller = controller {
            controller.load(url: url)
        } else {
            pendingOpen = url
        }
    }

    /// Kullanıcının yazdığı metni adres veya arama sorgusuna çevirip açar.
    func open(input: String) {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        lastRequestedInput = trimmed
        open(url: VideoURLResolver.resolve(trimmed))
    }
}

// MARK: - Girdi çözümleme

enum VideoURLResolver {
    /// "youtube.com", "https://..." veya "kedi videoları" gibi girdileri hedef URL'ye çevirir.
    static func resolve(_ input: String) -> URL {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let direct = directURL(from: trimmed) {
            return direct
        }
        var components = URLComponents(string: "https://duckduckgo.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: trimmed)]
        return components?.url ?? URL(string: "https://duckduckgo.com/")!
    }

    static func directURL(from input: String) -> URL? {
        guard !input.isEmpty, !input.contains(where: { $0.isWhitespace }) else { return nil }

        if let url = URL(string: input),
           let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
           let host = url.host, host.contains(".") {
            return url
        }

        if !input.contains(":"), input.contains("."), !input.hasPrefix("."), !input.hasSuffix("."), !input.contains("@") {
            let candidate = "https://" + input
            if let url = URL(string: candidate), let host = url.host, host.contains(".") {
                return url
            }
        }
        return nil
    }
}
