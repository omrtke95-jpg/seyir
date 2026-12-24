import SwiftUI
import UIKit
import UserNotifications
import CoreLocation

struct SettingsView: View {
    @EnvironmentObject private var recorder: TripRecorder
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var config: RemoteConfigService
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage(SettingsKeys.autoDetectDrives) private var autoDetectDrives = true
    @AppStorage(SettingsKeys.energyConsumptionPer100) private var energyConsumption = 17.0
    @AppStorage(SettingsKeys.energyUnitPrice) private var energyUnitPrice = 0.0
    @AppStorage(SettingsKeys.notifyOnTripEnd) private var notifyOnTripEnd = true
    @AppStorage(SettingsKeys.speedColoredRoute) private var speedColoredRoute = true

    @State private var consumptionText = ""
    @State private var unitPriceText = ""
    @State private var didLoadEnergyFields = false
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var showDeleteAllConfirm = false
    @State private var sharePayload: SharePayload?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        header
                        statusCard
                        recordingCard
                        energyCard
                        permissionsCard
                        remoteCard
                        dataCard
                        aboutCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                refreshNotificationStatus()
                loadEnergyFieldsIfNeeded()
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active { refreshNotificationStatus() }
            }
            .confirmationDialog(
                "Tüm veriler silinsin mi?",
                isPresented: $showDeleteAllConfirm,
                titleVisibility: .visible
            ) {
                Button("Tümünü Sil", role: .destructive) { store.deleteAll() }
                Button("Vazgeç", role: .cancel) {}
            } message: {
                Text("Tüm yolculuklar, rotalar ve notlar kalıcı olarak silinecek.")
            }
            .sheet(item: $sharePayload) { payload in
                ShareSheet(items: payload.urls)
            }
        }
    }

    // MARK: Başlık

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("AYARLAR")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .tracking(2.4)
                    .foregroundStyle(Theme.accent)
                Text("Tercihlerin")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer()
            StatusPill(text: "v\(AppInfo.version)", color: Theme.textSecondary, symbol: "app.badge")
        }
        .padding(.top, 4)
    }

    // MARK: Durum özeti

    private var statusCard: some View {
        HStack(spacing: 8) {
            statusTile(
                icon: "record.circle.fill",
                title: "Kayıt",
                value: recorder.isRecording ? "Açık" : "Kapalı",
                tint: recorder.isRecording ? Theme.accent : Theme.textTertiary
            )
            statusTile(
                icon: "location.fill",
                title: "Konum",
                value: locationShortStatus,
                tint: locationTint
            )
            statusTile(
                icon: "map.fill",
                title: "Yolculuk",
                value: "\(store.completedTrips.count)",
                tint: Theme.blue
            )
        }
    }

    private func statusTile(icon: String, title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(tint)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
    }

    private var locationShortStatus: String {
        switch recorder.authorizationStatus {
        case .authorizedAlways: return "Her Zaman"
        case .authorizedWhenInUse: return "Kullanırken"
        case .denied: return "Reddedildi"
        case .restricted: return "Kısıtlı"
        case .notDetermined: return "İzin yok"
        @unknown default: return "Bilinmiyor"
        }
    }

    private var locationTint: Color {
        switch recorder.authorizationStatus {
        case .authorizedAlways: return Theme.accent
        case .authorizedWhenInUse: return Theme.amber
        case .denied, .restricted: return Theme.red
        default: return Theme.textTertiary
        }
    }

    // MARK: Kayıt

    private var recordingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Kayıt", subtitle: "Yolculuk defteri")

            Toggle(isOn: $autoDetectDrives) {
                SettingsRow(
                    icon: "location.circle.fill",
                    title: "Otomatik sürüş algılama",
                    subtitle: "Araç ~18 km/sa üstüne çıkınca kaydı başlatır, 5 dk hareketsiz kalınca bitirir",
                    tint: Theme.accent
                )
            }
            .tint(Theme.accent)
            .onChange(of: autoDetectDrives) { _, newValue in
                recorder.setAutoDetection(enabled: newValue)
            }

            divider

            Toggle(isOn: $notifyOnTripEnd) {
                SettingsRow(
                    icon: "bell.badge.fill",
                    title: "Bitiş bildirimi",
                    subtitle: "Bildirime dokununca yolculuk özeti açılır",
                    tint: Theme.amber
                )
            }
            .tint(Theme.accent)

            divider

            Toggle(isOn: $speedColoredRoute) {
                SettingsRow(
                    icon: "paintpalette.fill",
                    title: "Hız renkli rota",
                    subtitle: "Haritada yavaş, orta ve hızlı bölgeleri renklendir",
                    tint: Theme.blue
                )
            }
            .tint(Theme.accent)
        }
        .card()
    }

    // MARK: Enerji ve maliyet

    private var energyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Enerji & Maliyet", subtitle: "Elektrikli araç tüketimi ve yolculuk ücreti")

            VStack(alignment: .leading, spacing: 6) {
                Text("Tüketim (kWh / 100 km)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                TextField("17", text: $consumptionText)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .keyboardType(.decimalPad)
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Theme.bgElevated)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Theme.stroke, lineWidth: 1)
                    )
                    .onChange(of: consumptionText) { _, newValue in
                        if let value = Self.parseNumber(newValue), value > 0, value <= 200 {
                            energyConsumption = value
                        }
                    }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Birim fiyat (₺ / kWh)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                TextField("Örn. 3,50", text: $unitPriceText)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .keyboardType(.decimalPad)
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Theme.bgElevated)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Theme.stroke, lineWidth: 1)
                    )
                    .onChange(of: unitPriceText) { _, newValue in
                        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                        if trimmed.isEmpty {
                            energyUnitPrice = 0
                        } else if let value = Self.parseNumber(trimmed), value >= 0, value <= 100_000 {
                            energyUnitPrice = value
                        }
                    }
            }

            if energyUnitPrice > 0 {
                infoLine("10 km yolculuk ≈", Formatters.currency(AppSettings.energyCost(distanceMeters: 10_000)), tint: Theme.accent)
            } else {
                Text("Yolculuk ücretlerini geçmişte görmek için elektrik birim fiyatını (₺/kWh) girin.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }

    private func loadEnergyFieldsIfNeeded() {
        guard !didLoadEnergyFields else { return }
        consumptionText = Self.inputString(energyConsumption)
        unitPriceText = energyUnitPrice > 0 ? Self.inputString(energyUnitPrice) : ""
        didLoadEnergyFields = true
    }

    private static func parseNumber(_ text: String) -> Double? {
        let normalized = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
        return Double(normalized)
    }

    private static func inputString(_ value: Double) -> String {
        if value == value.rounded() { return String(format: "%.0f", value) }
        return String(format: "%.2f", value).replacingOccurrences(of: ".", with: ",")
    }

    private var divider: some View {
        Rectangle().fill(Theme.stroke).frame(height: 1)
    }

    // MARK: İzinler

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "İzinler", subtitle: "Arka planda kesintisiz kayıt için gerekli")

            permissionRow(
                icon: "location.fill",
                tint: Theme.blue,
                title: "Konum",
                subtitle: locationPermissionDescription,
                statusText: locationShortStatus,
                statusColor: locationTint,
                buttonTitle: locationButtonTitle,
                action: handleLocationAction
            )

            divider

            permissionRow(
                icon: "bell.fill",
                tint: Theme.amber,
                title: "Bildirimler",
                subtitle: notificationDescription,
                statusText: notificationShortStatus,
                statusColor: notificationTint,
                buttonTitle: notificationButtonTitle,
                action: handleNotificationAction
            )
        }
        .card()
    }

    private var locationPermissionDescription: String {
        switch recorder.authorizationStatus {
        case .authorizedAlways:
            return "Her Zaman izni açık. Ekran kilitliyken ve arka plandayken konum takip edilir."
        case .authorizedWhenInUse:
            return "Şu an yalnızca uygulama açıkken izin var. Arka plan kaydı için 'Her Zaman' seçilmeli."
        case .denied, .restricted:
            return "Konum izni kapalı. Ayarlar > Gizlilik > Konum Hizmetleri > Seyir'den açın."
        default:
            return "Yolculuk kaydı için konum izni gerekli. Önce 'Kullanırken', ardından 'Her Zaman' seçin."
        }
    }

    private var locationButtonTitle: String? {
        switch recorder.authorizationStatus {
        case .notDetermined, .authorizedWhenInUse: return "İzin Ver"
        case .denied, .restricted: return "Ayarları Aç"
        default: return nil
        }
    }

    private func handleLocationAction() {
        switch recorder.authorizationStatus {
        case .notDetermined, .authorizedWhenInUse:
            recorder.requestLocationPermission()
        case .denied, .restricted:
            openSystemSettings()
        default:
            break
        }
    }

    private var notificationDescription: String {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral:
            return "Yolculuk bittiğinde özet bildirimi gönderilir."
        case .denied:
            return "Bildirim izni kapalı. Ayarlar'dan açabilirsiniz."
        default:
            return "Yolculuk bittiğinde haber vermemiz için bildirim izni verin."
        }
    }

    private var notificationShortStatus: String {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral: return "Açık"
        case .denied: return "Kapalı"
        default: return "İzin yok"
        }
    }

    private var notificationTint: Color {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral: return Theme.accent
        case .denied: return Theme.red
        default: return Theme.textTertiary
        }
    }

    private var notificationButtonTitle: String? {
        switch notificationStatus {
        case .notDetermined: return "İzin Ver"
        case .denied: return "Ayarları Aç"
        default: return nil
        }
    }

    private func handleNotificationAction() {
        switch notificationStatus {
        case .notDetermined:
            NotificationManager.shared.requestAuthorization { _ in
                refreshNotificationStatus()
            }
        case .denied:
            openSystemSettings()
        default:
            break
        }
    }

    private func permissionRow(
        icon: String,
        tint: Color,
        title: String,
        subtitle: String,
        statusText: String,
        statusColor: Color,
        buttonTitle: String?,
        action: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(symbol: icon, tint: tint, size: 36)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(statusText)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(statusColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(statusColor.opacity(0.14)))
                }
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let buttonTitle {
                    Button(buttonTitle, action: action)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(tint)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func refreshNotificationStatus() {
        NotificationManager.shared.authorizationStatus { status in
            notificationStatus = status
        }
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: Uzaktan güncelleme

    private var remoteCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Uzaktan Yapılandırma", subtitle: "Duyuru, haftalık hedef ve sürüm bilgisi")

            Text("JSON yapılandırma adresi")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)

            TextField("https://ornek.com/seyir-config.json", text: $config.configURLString)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Theme.bgElevated)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Theme.stroke, lineWidth: 1)
                )

            Button {
                Task { await config.refresh() }
            } label: {
                if config.isRefreshing {
                    HStack(spacing: 8) {
                        ProgressView().tint(Color(red: 0.03, green: 0.10, blue: 0.08))
                        Text("Güncelleniyor…")
                    }
                } else {
                    Label("Şimdi Güncelle", systemImage: "arrow.clockwise")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(config.isRefreshing)

            VStack(spacing: 8) {
                infoLine("Kaynak", config.source)
                infoLine("Yapılandırma sürümü", "v\(config.config.configVersion)")
                infoLine("Son güncelleme", config.lastUpdated.map { Formatters.dateTime($0) } ?? "—")
                infoLine("Uygulama sürümü", "\(AppInfo.version) (\(AppInfo.build))")
                if let latest = config.config.latestVersion, config.config.isUpdateAvailable() {
                    infoLine("Yeni sürüm", latest, tint: Theme.blue)
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white.opacity(0.035))
            )

            if let error = config.lastError {
                Text(error)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("Adres boşsa yerleşik yapılandırma kullanılır. Adres girildiğinde Seyir açılışta, ön plana dönünce ve 'Şimdi Güncelle' ile JSON'u çeker ve önbelleğe alır. Yeni sürüm bilgisi gelirse ana ekranda güncelleme kartı görünür. Uygulamanın kendisi App Store / TestFlight üzerinden güncellenir.")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private func infoLine(_ title: String, _ value: String, tint: Color = Theme.textSecondary) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
        }
    }

    // MARK: Veriler

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(
                title: "Veriler",
                subtitle: "\(store.trips.count) yolculuk kayıtlı • \(store.sampleCount) örnek"
            )

            actionRow(
                icon: "tablecells.fill",
                title: "Tüm yolculukları CSV olarak paylaş",
                tint: Theme.blue,
                disabled: store.trips.isEmpty,
                action: shareAllCSV
            )
            divider
            actionRow(
                icon: "externaldrive.fill",
                title: "Yedek al (JSON)",
                tint: Theme.accent,
                disabled: store.trips.isEmpty,
                action: shareBackup
            )
            divider
            actionRow(
                icon: "sparkles",
                title: store.sampleCount > 0 ? "Örnek verileri yenile" : "Örnek verileri yükle",
                tint: Theme.purple,
                disabled: false,
                action: { SampleTrips.install() }
            )
            if store.sampleCount > 0 {
                divider
                actionRow(
                    icon: "sparkles",
                    title: "Örnek verileri sil",
                    tint: Theme.amber,
                    disabled: false,
                    action: { store.deleteSampleTrips() }
                )
            }
            divider
            actionRow(
                icon: "trash.fill",
                title: "Tüm verileri sil",
                tint: Theme.red,
                disabled: store.trips.isEmpty,
                action: { showDeleteAllConfirm = true }
            )
        }
        .card()
    }

    private func actionRow(icon: String, title: String, tint: Color, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                IconBadge(symbol: icon, tint: tint, size: 34)
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
    }

    private func shareAllCSV() {
        if let url = TripExporter.summaryCSVURL(trips: store.trips) {
            sharePayload = SharePayload(urls: [url])
        }
    }

    private func shareBackup() {
        if let url = TripExporter.backupJSONURL(trips: store.trips) {
            sharePayload = SharePayload(urls: [url])
        }
    }

    // MARK: Hakkında

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Hakkında", subtitle: "Seyir \(AppInfo.version) (\(AppInfo.build))")

            aboutLine("Seyir yalnızca iPhone üzerinde çalışır; CarPlay entegrasyonu içermez. Konum ve yolculuk verileriniz cihazınızda işlenir ve saklanır, sunucuya gönderilmez.")
            aboutLine("Uzaktan yapılandırma; duyuru, haftalık hedef ve sürüm bilgisini günceller. Uygulama ikilisi App Store / TestFlight üzerinden güncellenir.")
            aboutLine("Sürüş puanı ve enerji/maliyet tahmini bilgilendirme amaçlıdır; güvenlik veya tüketim ölçümü değildir.")
        }
        .card()
    }

    private func aboutLine(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(Theme.accent.opacity(0.6))
                .frame(width: 5, height: 5)
                .padding(.top, 6)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
