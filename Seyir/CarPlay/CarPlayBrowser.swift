import Foundation
import CarPlay
import UIKit

// MARK: - Modeller

struct BrowserLink: Hashable {
    let title: String
    let url: URL
}

struct BrowserPage {
    let url: URL
    let title: String
    let paragraphs: [String]
    let links: [BrowserLink]
}

struct BrowserSearchResult: Hashable {
    let title: String
    let url: URL
}

enum BrowserEngineError: LocalizedError {
    case invalidResponse
    case httpStatus(Int)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Sunucudan geçerli bir yanıt gelmedi."
        case .httpStatus(let code):
            if code == 404 { return "Sayfa bulunamadı (404)." }
            if code == 401 || code == 403 { return "Bu sayfaya erişim izni yok (\(code))." }
            if code >= 500 { return "Sunucu şu anda yanıt veremiyor (\(code))." }
            return "Sunucu \(code) koduyla yanıt verdi."
        }
    }
}

// MARK: - Tarayıcı motoru (ağ + sadeleştirme)

struct BrowserEngine {

    // MARK: Ağ

    func loadPage(url: URL) async throws -> BrowserPage {
        let (html, finalURL) = try await fetchHTML(url)
        return BrowserEngine.parsePage(html: html, url: finalURL)
    }

    func search(query: String) async throws -> [BrowserSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        if var components = URLComponents(string: "https://html.duckduckgo.com/html/") {
            components.queryItems = [
                URLQueryItem(name: "q", value: trimmed),
                URLQueryItem(name: "kl", value: "tr-tr")
            ]
            if let url = components.url {
                let (html, base) = try await fetchHTML(url)
                let results = BrowserEngine.parseSearchResults(html: html, baseURL: base)
                if !results.isEmpty { return Array(results.prefix(10)) }
            }
        }

        // Yedek: DuckDuckGo Lite
        if var components = URLComponents(string: "https://lite.duckduckgo.com/lite/") {
            components.queryItems = [URLQueryItem(name: "q", value: trimmed)]
            if let url = components.url {
                let (html, base) = try await fetchHTML(url)
                let results = BrowserEngine.parseSearchResults(html: html, baseURL: base)
                return Array(results.prefix(10))
            }
        }
        return []
    }

    private func fetchHTML(_ url: URL) async throws -> (html: String, finalURL: URL) {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )
        request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        request.setValue("tr-TR,tr;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw BrowserEngineError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw BrowserEngineError.httpStatus(http.statusCode) }

        let limited = Data(data.prefix(1_500_000))
        let html = String(data: limited, encoding: .utf8)
            ?? String(data: limited, encoding: .isoLatin1)
            ?? ""
        return (html, response.url ?? url)
    }

    // MARK: Girdi çözümleme

    /// Girdi bir URL/alan adıysa URL döndürür; değilse nil (arama yapılır).
    static func directURL(from input: String) -> URL? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(" ") else { return nil }

        if let url = URL(string: trimmed),
           let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
           let host = url.host, host.contains(".") {
            return url
        }

        if !trimmed.contains(":"), trimmed.contains("."), !trimmed.hasPrefix("."), !trimmed.hasSuffix(".") {
            let candidate = "https://" + trimmed
            if let url = URL(string: candidate), let host = url.host, host.contains(".") {
                return url
            }
        }
        return nil
    }

    // MARK: Sayfa ayrıştırma

    static func parsePage(html: String, url: URL) -> BrowserPage {
        let rawTitle = firstMatch(in: html, pattern: #"(?is)<title[^>]*>(.*?)</title>"#)
            ?? firstMatch(in: html, pattern: #"(?is)<meta[^>]+property=["']og:title["'][^>]*content=["']([^"']*)["']"#)
            ?? url.host?.replacingOccurrences(of: "www.", with: "")
            ?? "Sayfa"
        let cleanedTitle = cleanText(rawTitle)
        let title = cleanedTitle.isEmpty ? "Sayfa" : String(cleanedTitle.prefix(70))
        let paragraphs = readableChunks(html: html)
        let links = extractLinks(html: html, baseURL: url)
        return BrowserPage(url: url, title: title, paragraphs: paragraphs, links: links)
    }

    static func readableChunks(html: String, maxChars: Int = 320, maxItems: Int = 6) -> [String] {
        let body = removeNoise(html)

        var paragraphs: [String] = []
        for match in allMatches(in: body, pattern: #"(?is)<(p|h[1-3]|li)[^>]*>(.*?)</\1>"#) {
            guard match.groups.count >= 2 else { continue }
            let text = cleanText(match.groups[1])
            if text.count >= 30 {
                paragraphs.append(text)
            }
        }

        var chunks: [String] = []
        if paragraphs.count >= 2 {
            var buffer = ""
            for paragraph in paragraphs {
                if buffer.isEmpty {
                    buffer = paragraph
                } else if buffer.count + paragraph.count + 1 <= maxChars {
                    buffer += " " + paragraph
                } else {
                    chunks.append(buffer)
                    buffer = paragraph
                }
                if chunks.count >= maxItems { break }
            }
            if chunks.count < maxItems, !buffer.isEmpty {
                chunks.append(buffer)
            }
        }

        if chunks.count < 2 {
            chunks = splitIntoChunks(cleanText(body), maxChars: maxChars, maxItems: maxItems)
        }

        return Array(chunks.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.prefix(maxItems))
    }

    private static func splitIntoChunks(_ text: String, maxChars: Int, maxItems: Int) -> [String] {
        guard !text.isEmpty else { return [] }
        var chunks: [String] = []
        var current = ""
        for word in text.split(separator: " ") {
            let piece = String(word)
            if current.isEmpty {
                current = piece
            } else if current.count + piece.count + 1 <= maxChars {
                current += " " + piece
            } else {
                chunks.append(String(current.prefix(maxChars)))
                current = piece
                if chunks.count >= maxItems { return chunks }
            }
        }
        if !current.isEmpty, chunks.count < maxItems {
            chunks.append(String(current.prefix(maxChars)))
        }
        return chunks
    }

    static func extractLinks(html: String, baseURL: URL) -> [BrowserLink] {
        let body = removeNoise(html)
        var links: [BrowserLink] = []
        var seen = Set<String>()

        for match in allMatches(in: body, pattern: #"(?is)<a\s+([^>]+)>(.*?)</a>"#) {
            guard match.groups.count >= 2 else { continue }
            let attributes = match.groups[0]
            let inner = match.groups[1]

            guard let href = firstMatch(in: attributes, pattern: #"(?i)href\s*=\s*["']([^"']+)["']"#)
                ?? firstMatch(in: attributes, pattern: #"(?i)href\s*=\s*([^\s>]+)"#) else { continue }

            let title = cleanText(inner)
            guard title.count >= 2 else { continue }

            let trimmedHref = href.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = trimmedHref.lowercased()
            if lower.hasPrefix("#") || lower.hasPrefix("javascript:") || lower.hasPrefix("mailto:")
                || lower.hasPrefix("tel:") || lower.hasPrefix("data:") || lower.isEmpty {
                continue
            }

            guard let resolved = URL(string: trimmedHref, relativeTo: baseURL)?.absoluteURL,
                  let scheme = resolved.scheme?.lowercased(), scheme == "http" || scheme == "https",
                  let host = resolved.host, host.contains(".") else { continue }

            let key = resolved.absoluteString
            if seen.contains(key) { continue }
            seen.insert(key)

            links.append(BrowserLink(title: String(title.prefix(80)), url: resolved))
            if links.count >= 24 { break }
        }
        return links
    }

    // MARK: Arama sonuçları

    static func parseSearchResults(html: String, baseURL: URL) -> [BrowserSearchResult] {
        var results: [BrowserSearchResult] = []
        var seen = Set<String>()

        for match in allMatches(in: html, pattern: #"(?is)<a\s+([^>]+)>(.*?)</a>"#) {
            guard match.groups.count >= 2 else { continue }
            let attributes = match.groups[0]
            let inner = match.groups[1]

            let classValue = firstMatch(in: attributes, pattern: #"(?i)class\s*=\s*["']([^"']*)["']"#)?.lowercased() ?? ""
            let href = firstMatch(in: attributes, pattern: #"(?i)href\s*=\s*["']([^"']+)["']"#) ?? ""
            guard !href.isEmpty else { continue }

            let isResultAnchor = classValue.contains("result__a") || classValue.contains("result-link")
            guard isResultAnchor || href.contains("uddg=") else { continue }

            let title = cleanText(inner)
            guard title.count >= 2 else { continue }

            let normalizedHref = href.hasPrefix("//") ? "https:" + href : href
            guard let rawURL = URL(string: normalizedHref, relativeTo: baseURL)?.absoluteURL else { continue }

            var actualURL = rawURL
            if let components = URLComponents(url: rawURL, resolvingAgainstBaseURL: false),
               let target = components.queryItems?.first(where: { $0.name == "uddg" })?.value,
               let decoded = URL(string: target) {
                actualURL = decoded
            }

            guard let scheme = actualURL.scheme?.lowercased(), scheme == "http" || scheme == "https",
                  let host = actualURL.host?.lowercased(), !host.contains("duckduckgo.com") else { continue }

            let key = actualURL.absoluteString
            if seen.contains(key) { continue }
            seen.insert(key)

            results.append(BrowserSearchResult(title: String(title.prefix(90)), url: actualURL))
            if results.count >= 12 { break }
        }
        return results
    }

    // MARK: Hata mesajı

    static func friendlyMessage(for error: Error) -> String {
        if let engineError = error as? BrowserEngineError {
            return engineError.errorDescription ?? "Sayfa açılamadı."
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost:
                return "İnternet bağlantısı yok görünüyor."
            case .timedOut:
                return "Bağlantı zaman aşımına uğradı."
            case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
                return "Adres bulunamadı veya sunucuya ulaşılamadı."
            case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate:
                return "Güvenli bağlantı kurulamadı."
            default:
                return "Ağ hatası: \(urlError.localizedDescription)"
            }
        }
        return error.localizedDescription
    }

    // MARK: Metin yardımcıları

    static func cleanText(_ raw: String) -> String {
        var text = replacing(#"(?is)<(script|style)[^>]*>.*?</\1>"#, in: raw, with: " ")
        text = replacing(#"(?s)<[^>]+>"#, in: text, with: " ")
        text = decodeEntities(text)
        text = replacing(#"\s+"#, in: text, with: " ")
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func removeNoise(_ html: String) -> String {
        var text = replacing(#"(?s)<!--.*?-->"#, in: html, with: " ")
        text = replacing(
            #"(?is)<(script|style|noscript|svg|template|iframe|nav|footer|header|form)[^>]*>.*?</\1>"#,
            in: text,
            with: " "
        )
        return text
    }

    static func decodeEntities(_ input: String) -> String {
        var result = input
        let named: [(String, String)] = [
            ("&nbsp;", " "), ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""),
            ("&#39;", "'"), ("&apos;", "'"), ("&hellip;", "…"), ("&mdash;", "—"), ("&ndash;", "–"),
            ("&rsquo;", "’"), ("&lsquo;", "‘"), ("&ldquo;", "“"), ("&rdquo;", "”"),
            ("&copy;", "©"), ("&middot;", "·"), ("&raquo;", "»"), ("&laquo;", "«"),
            ("&deg;", "°"), ("&euro;", "€"), ("&pound;", "£")
        ]
        for (entity, value) in named {
            result = result.replacingOccurrences(of: entity, with: value)
        }

        if let regex = try? NSRegularExpression(pattern: #"(?i)&#(x?)([0-9a-f]+);"#, options: []) {
            let original = result as NSString
            let matches = regex.matches(in: result, options: [], range: NSRange(location: 0, length: original.length))
            for match in matches.reversed() {
                guard match.numberOfRanges >= 3, let range = Range(match.range, in: result) else { continue }
                let hexFlag = original.substring(with: match.range(at: 1))
                let digits = original.substring(with: match.range(at: 2))
                let radix = hexFlag.isEmpty ? 10 : 16
                if let value = UInt32(digits, radix: radix), let scalar = UnicodeScalar(value) {
                    result.replaceSubrange(range, with: String(Character(scalar)))
                }
            }
        }
        return result
    }

    private static func replacing(_ pattern: String, in text: String, with replacement: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: replacement)
    }

    static func firstMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []),
              let match = regex.firstMatch(in: text, options: [], range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[range])
    }

    private static func allMatches(in text: String, pattern: String) -> [(full: String, groups: [String])] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return [] }
        let nsRange = NSRange(text.startIndex..., in: text)
        return regex.matches(in: text, options: [], range: nsRange).map { match in
            let full = Range(match.range, in: text).map { String(text[$0]) } ?? ""
            var groups: [String] = []
            if match.numberOfRanges > 1 {
                for index in 1..<match.numberOfRanges {
                    if let range = Range(match.range(at: index), in: text) {
                        groups.append(String(text[range]))
                    } else {
                        groups.append("")
                    }
                }
            }
            return (full, groups)
        }
    }
}

// MARK: - CarPlay tarayıcı denetleyicisi

/// CarPlay'de gerçek bir WKWebView gömülemediği için tarayıcı; arama, sonuç listesi,
/// sadeleştirilmiş sayfa metni ve bağlantı listesi şablonlarıyla çalışır.
@MainActor
final class CarPlayBrowserController: NSObject, CPSearchTemplateDelegate {

    private struct HistoryEntry: Codable {
        let title: String
        let urlString: String
        let host: String
        let date: Date
    }

    private let interfaceController: CPInterfaceController
    private let engine = BrowserEngine()
    private let historyKey = "carplay.browser.history"

    /// CPSearchTemplate'te seçilen öğelerin eylemleri (delegate seçimi bildirir).
    private var searchActions: [ObjectIdentifier: () -> Void] = [:]
    private var latestQuery = ""

    private(set) var homeTemplate: CPListTemplate
    private var config: RemoteConfig = RemoteConfigService.shared.config

    init(interfaceController: CPInterfaceController) {
        self.interfaceController = interfaceController
        self.homeTemplate = CPListTemplate(title: "Tarayıcı", sections: [])
        super.init()
        reloadHome()
    }

    // MARK: Ana sayfa

    func applyConfig(_ newConfig: RemoteConfig) {
        config = newConfig
        reloadHome()
    }

    func reloadHome() {
        guard config.browserEnabled else {
            let item = makeItem(
                "Tarayıcı geçici olarak kapalı",
                "Uzaktan yapılandırma tarayıcıyı devre dışı bıraktı",
                symbol: "globe",
                accessory: .none
            )
            homeTemplate.updateSections([CPListSection(items: [item], header: "TARAYICI", sectionIndexTitle: nil)])
            return
        }

        var sections: [CPListSection] = []

        let searchItem = makeItem(
            "Adres veya arama gir",
            "URL yazın ya da DuckDuckGo ile arayın",
            symbol: "magnifyingglass",
            accessory: .disclosureIndicator
        )
        searchItem.handler = { [weak self] _, completion in
            completion()
            Task { @MainActor in self?.presentSearch() }
        }
        sections.append(CPListSection(items: [searchItem], header: "WEB'DE GEZİN", sectionIndexTitle: nil))

        let quickLinks: [(QuickLink, URL)] = config.browserQuickLinks.compactMap { link in
            guard let url = link.resolvedURL else { return nil }
            return (link, url)
        }
        if !quickLinks.isEmpty {
            let items = quickLinks.map { pair -> CPListItem in
                let item = makeItem(
                    pair.0.title,
                    pair.1.host?.replacingOccurrences(of: "www.", with: ""),
                    symbol: "link",
                    accessory: .disclosureIndicator
                )
                let url = pair.1
                item.handler = { [weak self] _, completion in
                    completion()
                    Task { @MainActor in self?.openURL(url) }
                }
                return item
            }
            sections.append(CPListSection(items: items, header: "HIZLI BAĞLANTILAR", sectionIndexTitle: nil))
        }

        let history = loadHistory().prefix(5)
        if !history.isEmpty {
            let items = history.map { entry -> CPListItem in
                let item = makeItem(entry.title, entry.host, symbol: "clock.arrow.circlepath", accessory: .disclosureIndicator)
                if let url = URL(string: entry.urlString) {
                    item.handler = { [weak self] _, completion in
                        completion()
                        Task { @MainActor in self?.openURL(url) }
                    }
                }
                return item
            }
            sections.append(CPListSection(items: items, header: "SON GEZİLENLER", sectionIndexTitle: nil))
        }

        homeTemplate.updateSections(sections)
    }

    // MARK: Arama

    private func presentSearch() {
        searchActions.removeAll()
        latestQuery = ""
        let search = CPSearchTemplate()
        search.delegate = self
        interfaceController.pushTemplate(search, animated: true, completion: nil)
    }

    func searchTemplate(
        _ searchTemplate: CPSearchTemplate,
        updatedSearchText searchText: String,
        completionHandler: @escaping ([CPListItem]) -> Void
    ) {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        latestQuery = query
        searchActions.removeAll()

        guard !query.isEmpty else {
            completionHandler([])
            return
        }

        var items: [CPListItem] = []

        if let url = BrowserEngine.directURL(from: query) {
            let detail = url.host?.replacingOccurrences(of: "www.", with: "") ?? url.absoluteString
            let item = makeItem("Aç: \(detail)", url.absoluteString, symbol: "link", accessory: .disclosureIndicator)
            searchActions[ObjectIdentifier(item)] = { [weak self] in
                self?.openURL(url)
            }
            items.append(item)
        }

        let searchItem = makeItem(
            "Ara: \(query)",
            "DuckDuckGo ile web araması",
            symbol: "magnifyingglass",
            accessory: .disclosureIndicator
        )
        let capturedQuery = query
        searchActions[ObjectIdentifier(searchItem)] = { [weak self] in
            self?.runSearch(query: capturedQuery)
        }
        items.append(searchItem)

        completionHandler(Array(items.prefix(6)))
    }

    func searchTemplate(
        _ searchTemplate: CPSearchTemplate,
        selectedResult item: CPListItem,
        completionHandler: @escaping () -> Void
    ) {
        let action = searchActions.removeValue(forKey: ObjectIdentifier(item))
        completionHandler()
        action?()
    }

    func searchTemplateSearchButtonPressed(_ searchTemplate: CPSearchTemplate) {
        let query = latestQuery
        guard !query.isEmpty else { return }
        runSearch(query: query)
    }

    private func runSearch(query: String) {
        let loadingItem = makeItem("Aranıyor…", "DuckDuckGo", symbol: "hourglass", accessory: .none)
        let template = CPListTemplate(
            title: "Sonuçlar",
            sections: [CPListSection(items: [loadingItem], header: "ARANIYOR", sectionIndexTitle: nil)]
        )
        interfaceController.pushTemplate(template, animated: true, completion: nil)

        Task { @MainActor in
            do {
                let results = try await engine.search(query: query)
                guard !results.isEmpty else {
                    let empty = makeItem("Sonuç bulunamadı", "Farklı kelimelerle deneyin", symbol: "magnifyingglass", accessory: .none)
                    template.updateSections([CPListSection(items: [empty], header: "SONUÇLAR", sectionIndexTitle: nil)])
                    return
                }
                let items = results.map { result -> CPListItem in
                    let item = makeItem(
                        result.title,
                        result.url.host?.replacingOccurrences(of: "www.", with: ""),
                        symbol: "doc.text",
                        accessory: .disclosureIndicator
                    )
                    let url = result.url
                    item.handler = { [weak self] _, completion in
                        completion()
                        Task { @MainActor in self?.openURL(url) }
                    }
                    return item
                }
                template.updateSections([CPListSection(items: items, header: "SONUÇLAR", sectionIndexTitle: nil)])
            } catch {
                let message = BrowserEngine.friendlyMessage(for: error)
                let item = makeItem("Arama başarısız", message, symbol: "exclamationmark.triangle", accessory: .none)
                template.updateSections([CPListSection(items: [item], header: "SONUÇLAR", sectionIndexTitle: nil)])
            }
        }
    }

    // MARK: Sayfa açma

    func openURL(_ url: URL) {
        let host = url.host?.replacingOccurrences(of: "www.", with: "") ?? "Sayfa"
        let loading = CPInformationTemplate(
            title: "Yükleniyor…",
            layout: .leading,
            items: [CPInformationItem(title: nil, detail: "\(host) yükleniyor…")],
            actions: []
        )
        interfaceController.pushTemplate(loading, animated: true, completion: nil)

        Task { @MainActor in
            do {
                let page = try await engine.loadPage(url: url)
                recordHistory(title: page.title, urlString: page.url.absoluteString)
                reloadHome()
                let template = makePageTemplate(page)
                replace(loading, with: template)
            } catch {
                let message = BrowserEngine.friendlyMessage(for: error)
                let template = makeErrorTemplate(url: url, message: message)
                replace(loading, with: template)
            }
        }
    }

    private func replace(_ old: CPTemplate, with new: CPTemplate) {
        guard interfaceController.topTemplate === old else { return }
        interfaceController.popTemplate(animated: false) { [weak self] _, _ in
            Task { @MainActor in
                self?.interfaceController.pushTemplate(new, animated: true, completion: nil)
            }
        }
    }

    private func makePageTemplate(_ page: BrowserPage) -> CPInformationTemplate {
        let items: [CPInformationItem]
        if page.paragraphs.isEmpty {
            items = [CPInformationItem(title: nil, detail: "Bu sayfada okunabilir metin bulunamadı.")]
        } else {
            items = page.paragraphs.map { CPInformationItem(title: nil, detail: $0) }
        }

        var actions: [CPTextButton] = []

        if !page.links.isEmpty {
            let links = Array(page.links.prefix(12))
            actions.append(
                CPTextButton(title: "Bağlantılar (\(links.count))", textStyle: .normal) { [weak self] _ in
                    Task { @MainActor in self?.pushLinks(links, pageTitle: page.title) }
                }
            )
        }

        let reloadURL = page.url
        actions.append(
            CPTextButton(title: "Yenile", textStyle: .normal) { [weak self] _ in
                Task { @MainActor in self?.openURL(reloadURL) }
            }
        )

        return CPInformationTemplate(title: page.title, layout: .leading, items: items, actions: actions)
    }

    private func pushLinks(_ links: [BrowserLink], pageTitle: String) {
        let items = links.map { link -> CPListItem in
            let item = makeItem(
                link.title,
                link.url.host?.replacingOccurrences(of: "www.", with: ""),
                symbol: "link",
                accessory: .disclosureIndicator
            )
            let url = link.url
            item.handler = { [weak self] _, completion in
                completion()
                Task { @MainActor in self?.openURL(url) }
            }
            return item
        }
        let template = CPListTemplate(
            title: "Bağlantılar",
            sections: [CPListSection(items: items, header: pageTitle, sectionIndexTitle: nil)]
        )
        interfaceController.pushTemplate(template, animated: true, completion: nil)
    }

    private func makeErrorTemplate(url: URL, message: String) -> CPInformationTemplate {
        let items = [
            CPInformationItem(title: "Adres", detail: url.absoluteString),
            CPInformationItem(title: "Sorun", detail: message)
        ]
        let retry = CPTextButton(title: "Tekrar Dene", textStyle: .confirm) { [weak self] _ in
            Task { @MainActor in self?.retryOpen(url) }
        }
        return CPInformationTemplate(title: "Sayfa açılamadı", layout: .leading, items: items, actions: [retry])
    }

    private func retryOpen(_ url: URL) {
        interfaceController.popTemplate(animated: false) { [weak self] _, _ in
            Task { @MainActor in self?.openURL(url) }
        }
    }

    // MARK: Geçmiş

    private func loadHistory() -> [HistoryEntry] {
        guard let data = UserDefaults.standard.data(forKey: historyKey),
              let entries = try? JSONDecoder().decode([HistoryEntry].self, from: data) else { return [] }
        return entries
    }

    private func recordHistory(title: String, urlString: String) {
        guard let url = URL(string: urlString) else { return }
        var entries = loadHistory()
        entries.removeAll { $0.urlString == urlString }
        let entry = HistoryEntry(
            title: title,
            urlString: urlString,
            host: url.host?.replacingOccurrences(of: "www.", with: "") ?? "",
            date: Date()
        )
        entries.insert(entry, at: 0)
        entries = Array(entries.prefix(10))
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: historyKey)
        }
    }

    // MARK: Yardımcı

    private func makeItem(
        _ text: String,
        _ detail: String?,
        symbol: String? = nil,
        accessory: CPListItemAccessoryType = .disclosureIndicator
    ) -> CPListItem {
        let image = symbol.flatMap { UIImage(systemName: $0) }
        return CPListItem(text: text, detailText: detail, image: image, accessoryImage: nil, accessoryType: accessory)
    }
}
