import SwiftUI

/// Telefon tarafındaki kontrol ekranı: CarPlay bağlantı durumu, adres gönderme ve hızlı bağlantılar.
struct VideoHomeView: View {
    @ObservedObject private var session = CarVideoSession.shared
    @ObservedObject private var updater = VideoUpdateService.shared
    @State private var address = ""
    @FocusState private var addressFocused: Bool

    private let bg = Color(red: 0.035, green: 0.050, blue: 0.090)
    private let card = Color(red: 0.078, green: 0.103, blue: 0.164)
    private let cardLight = Color(red: 0.110, green: 0.140, blue: 0.215)
    private let stroke = Color.white.opacity(0.075)
    private let secondary = Color(red: 0.62, green: 0.67, blue: 0.78)
    private let tertiary = Color(red: 0.43, green: 0.48, blue: 0.60)
    private let accent = Color(red: 0.282, green: 0.902, blue: 0.671)
    private let amber = Color(red: 1.00, green: 0.73, blue: 0.29)

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private let links: [QuickLink] = [
        QuickLink(title: "YouTube", subtitle: "m.youtube.com", urlString: "https://m.youtube.com", symbol: "play.rectangle.fill", tint: Color(red: 1.0, green: 0.42, blue: 0.42)),
        QuickLink(title: "TikTok", subtitle: "tiktok.com", urlString: "https://www.tiktok.com", symbol: "music.note", tint: Color(red: 0.40, green: 0.90, blue: 1.0)),
        QuickLink(title: "Netflix", subtitle: "netflix.com", urlString: "https://www.netflix.com", symbol: "film.fill", tint: Color(red: 1.0, green: 0.36, blue: 0.38)),
        QuickLink(title: "Google", subtitle: "google.com", urlString: "https://www.google.com", symbol: "magnifyingglass", tint: Color(red: 0.48, green: 0.69, blue: 1.0))
    ]

    private struct QuickLink: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let urlString: String
        let symbol: String
        let tint: Color
    }

    var body: some View {
        ZStack {
            bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    statusCard
                    updateCard
                    addressCard
                    quickLinksSection
                    notesCard
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 30)
            }
        }
        .preferredColorScheme(.dark)
        .onOpenURL { url in
            handleIncoming(url)
        }
        .onAppear {
            updater.check(silent: true)
        }
    }

    // MARK: Bölümler

    private var header: some View {
        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [accent, Color(red: 0.38, green: 0.64, blue: 1.0)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 50, height: 50)
                Image(systemName: "play.tv.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(Color(red: 0.024, green: 0.071, blue: 0.110))
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("Seyir Video")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                Text("CarPlay için deneysel tam ekran web + video")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(secondary)
            }
            Spacer(minLength: 0)
        }
    }

    private var statusCard: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill((session.isCarPlayActive ? accent : amber).opacity(0.16))
                    .frame(width: 34, height: 34)
                Circle()
                    .fill(session.isCarPlayActive ? accent : amber)
                    .frame(width: 11, height: 11)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(session.isCarPlayActive ? "CarPlay bağlı" : "CarPlay bekleniyor")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                Text(session.isCarPlayActive
                     ? "Seyir Video araç ekranında açık. Gönderdiğiniz adresler doğrudan CarPlay ekranında açılır."
                     : "Araç ekranında Seyir Video simgesine dokunun. Bağlanmadan önce gönderdiğiniz adres, CarPlay sahnesi açılınca yüklenir.")
                    .font(.system(size: 14))
                    .foregroundColor(secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(cardBackground)
    }

    private var updateCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(accent.opacity(0.14))
                        .frame(width: 36, height: 36)
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(accent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Uygulama Güncellemesi")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                    Text("Kurulu sürüm: \(updater.currentVersion) · Uzaktan güncelleme")
                        .font(.system(size: 12.5))
                        .foregroundColor(secondary)
                }
                Spacer(minLength: 0)
                if case .checking = updater.state {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: accent))
                } else {
                    Button {
                        updater.check()
                    } label: {
                        Text("Denetle")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(accent)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(accent.opacity(0.13))
                            )
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            updateStatus
        }
        .padding(16)
        .background(cardBackground)
    }

    @ViewBuilder
    private var updateStatus: some View {
        switch updater.state {
        case .idle:
            Text("Yeni sürüm yayınlandığında açılışta otomatik denetlenir. TrollStore kuruluysa güncelleme tek dokunuşla kurulur.")
                .font(.system(size: 13))
                .foregroundColor(secondary)
                .fixedSize(horizontal: false, vertical: true)
        case .checking:
            Text("Güncellemeler denetleniyor…")
                .font(.system(size: 13))
                .foregroundColor(secondary)
        case .upToDate(let current):
            infoRow(icon: "checkmark.seal.fill", text: "Uygulama güncel (sürüm \(current)).")
        case .failed(let message):
            infoRow(icon: "exclamationmark.triangle.fill", text: message)
        case .available(let release):
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(amber)
                    Text("Yeni sürüm mevcut: \(release.version)")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(.white)
                }
                if !release.notes.isEmpty {
                    Text(release.notes)
                        .font(.system(size: 13))
                        .foregroundColor(secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button {
                    updater.install(release)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.down.app.fill")
                            .font(.system(size: 14, weight: .semibold))
                        Text("TrollStore ile Güncelle")
                            .font(.system(size: 14.5, weight: .bold))
                    }
                    .foregroundColor(Color(red: 0.024, green: 0.071, blue: 0.110))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(accent)
                    )
                }
                .buttonStyle(PlainButtonStyle())
                Text("TrollStore yeni IPA'yı indirip aynı uygulamanın üzerine kurar; verileriniz korunur. TrollStore yoksa GitHub sürüm sayfası açılır.")
                    .font(.system(size: 12))
                    .foregroundColor(tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var addressCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("CarPlay'de aç")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)

            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "link")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(tertiary)
                    TextField("Adres veya arama", text: $address)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.white)
                        .tint(accent)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .focused($addressFocused)
                        .onSubmit {
                            launchAddress()
                        }
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 50)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Color(red: 0.035, green: 0.050, blue: 0.090))
                        .overlay(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .stroke(addressFocused ? accent.opacity(0.65) : stroke, lineWidth: 1)
                        )
                )

                Button(action: launchAddress) {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundColor(Color(red: 0.024, green: 0.071, blue: 0.110))
                        .frame(width: 50, height: 50)
                        .background(
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? accent.opacity(0.35) : accent)
                        )
                }
                .disabled(address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("CarPlay'de aç")
            }

            if let current = session.currentURLString {
                infoRow(icon: "play.circle.fill", text: "CarPlay'de açık: \(shortURL(current))")
            } else if let last = session.lastRequestedInput {
                infoRow(icon: "clock.arrow.circlepath", text: "Son gönderilen: \(shortURL(last))")
            }

            Text("Yazdığınız metin geçerli bir adres değilse DuckDuckGo'da aranır. Örn. youtube.com, netflix.com veya \"kedi videoları\".")
                .font(.system(size: 12.5))
                .foregroundColor(tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(cardBackground)
    }

    private var quickLinksSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            Text("Hızlı bağlantılar")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(links) { link in
                    Button {
                        open(urlString: link.urlString)
                    } label: {
                        HStack(spacing: 11) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(link.tint.opacity(0.16))
                                    .frame(width: 40, height: 40)
                                Image(systemName: link.symbol)
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundColor(link.tint)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(link.title)
                                    .font(.system(size: 15.5, weight: .bold))
                                    .foregroundColor(.white)
                                Text(link.subtitle)
                                    .font(.system(size: 12))
                                    .foregroundColor(secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(cardBackground)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
    }

    private var notesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Nasıl çalışır?")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)

            noteRow(icon: "shippingbox.fill", text: "Bu sürüm TrollStore ile yüklenen deneysel derlemedir; App Store'da yayınlanamaz. Yalnızca desteklenen iOS sürümlerinde (iOS 14.0–16.6.1, 16.7 RC veya 17.0) kurulabilir.")
            noteRow(icon: "car.fill", text: "CarPlay ekranında Seyir Video açılınca tam ekran web tarayıcı başlar. Adres çubuğu ve Türkçe Q klavye araç ekranındadır; dokunmatik ekranla kullanılır.")
            noteRow(icon: "video.fill", text: "YouTube ve TikTok gibi sitelerin mobil web sürümleri çalışabilir. Netflix gibi DRM korumalı siteler WKWebView'da çoğunlukla oynamaz; site tarafı zamanla değişebilir.")
            noteRow(icon: "exclamationmark.triangle.fill", text: "Yalnızca park hâlinde veya yolcu için kullanın. Sürüş sırasında ekranla etkileşime girmeyin.")
        }
        .padding(16)
        .background(cardBackground)
    }

    // MARK: Parçalar

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(card)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(stroke, lineWidth: 1)
            )
    }

    private func infoRow(icon: String, text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(accent)
            Text(text)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(secondary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
        }
    }

    private func noteRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(accent)
                .frame(width: 20, height: 20)
            Text(text)
                .font(.system(size: 13.5))
                .foregroundColor(secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    // MARK: Eylemler

    private func launchAddress() {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        addressFocused = false
        session.open(input: trimmed)
        address = ""
    }

    private func open(urlString: String) {
        guard let url = URL(string: urlString) else { return }
        session.open(url: url)
    }

    private func handleIncoming(_ url: URL) {
        guard url.scheme?.lowercased() == "seyirvideo" else { return }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let target = components.queryItems?.first(where: { $0.name == "url" })?.value,
              !target.isEmpty else { return }
        session.open(input: target)
    }

    private func shortURL(_ value: String) -> String {
        var text = value
        if text.hasPrefix("https://") { text.removeFirst("https://".count) }
        if text.hasPrefix("http://") { text.removeFirst("http://".count) }
        if text.hasPrefix("www.") { text.removeFirst("www.".count) }
        if text.hasSuffix("/") { text.removeLast() }
        return String(text.prefix(48))
    }
}
