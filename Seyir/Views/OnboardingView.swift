import SwiftUI
import UIKit
import UserNotifications
import CoreLocation

struct OnboardingView: View {
    @EnvironmentObject private var recorder: TripRecorder
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKeys.hasOnboarded) private var hasOnboarded = false

    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        ZStack {
            Theme.backgroundGradient.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 22) {
                    hero
                    featuresCard
                    permissionsCard
                    startSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
        .onAppear { refreshNotificationStatus() }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active { refreshNotificationStatus() }
        }
    }

    // MARK: Hero

    private var hero: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.08))
                    .frame(width: 158, height: 158)
                Circle()
                    .fill(Theme.accent.opacity(0.10))
                    .frame(width: 112, height: 112)
                    .offset(x: 26, y: -12)
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Theme.accentGradient)
                    .frame(width: 86, height: 86)
                    .shadow(color: Theme.accent.opacity(0.35), radius: 18, y: 8)
                Image(systemName: "car.fill")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(Color(red: 0.03, green: 0.10, blue: 0.08))
            }
            .padding(.top, 6)

            Text("Seyir")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)

            Text("Yolculuk defterin")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.accent)

            Text("Yolculuklarını tek dokunuşla ya da Kısayollar otomasyonuyla kaydeder; haritada özetini, haftalık ve aylık istatistiklerini gösterir.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 6)
        }
    }

    // MARK: Özellikler

    private var featuresCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            featureRow(
                icon: "car.fill",
                tint: Theme.accent,
                title: "Yolculuk kaydı",
                detail: "Yolculuğu tek dokunuşla başlat/durdur ya da Kısayollar otomasyonuyla otomatik başlat."
            )
            featureRow(
                icon: "map.fill",
                tint: Theme.blue,
                title: "Haritada yolculuk özeti",
                detail: "Mesafe, süre, ortalama ve maksimum hız, hız profili, sürüş puanı."
            )
            featureRow(
                icon: "chart.bar.xaxis",
                tint: Theme.amber,
                title: "Haftalık ve aylık istatistikler",
                detail: "Mesafe grafikleri, haftalık hedef, en yoğun gün ve daha fazlası."
            )
            featureRow(
                icon: "bolt.fill",
                tint: Theme.purple,
                title: "Kısayol otomasyonu",
                detail: "Kısayollar uygulamasında seyir://start ve seyir://stop adresleriyle otomatik başlatıp durdur."
            )
            featureRow(
                icon: "arrow.down.circle.fill",
                tint: Theme.accent,
                title: "Uzaktan yapılandırma",
                detail: "Duyurular, haftalık hedef ve yeni sürüm bildirimi uzaktan güncellenir."
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func featureRow(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(symbol: icon, tint: tint, size: 38)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Text(detail)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: İzinler

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "İzinler", subtitle: "Kayıt için iki izin yeterli")

            permissionRow(
                icon: "location.fill",
                tint: Theme.blue,
                title: "Konum",
                subtitle: locationDescription,
                statusText: locationStatusText,
                statusColor: locationStatusColor,
                buttonTitle: locationButtonTitle,
                action: handleLocationAction
            )

            Rectangle().fill(Theme.stroke).frame(height: 1)

            permissionRow(
                icon: "bell.fill",
                tint: Theme.amber,
                title: "Bildirimler",
                subtitle: notificationDescription,
                statusText: notificationStatusText,
                statusColor: notificationStatusColor,
                buttonTitle: notificationButtonTitle,
                action: handleNotificationAction
            )

            Text("Konum izni için 'Her Zaman' seçeneği, ekran kilitliyken ve arka plandayken yolculuğun kesintisiz kaydedilmesini sağlar.")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private var locationStatusText: String {
        switch recorder.authorizationStatus {
        case .authorizedAlways: return "Her Zaman"
        case .authorizedWhenInUse: return "Kullanırken"
        case .denied: return "Reddedildi"
        case .restricted: return "Kısıtlı"
        default: return "İzin yok"
        }
    }

    private var locationStatusColor: Color {
        switch recorder.authorizationStatus {
        case .authorizedAlways: return Theme.accent
        case .authorizedWhenInUse: return Theme.amber
        case .denied, .restricted: return Theme.red
        default: return Theme.textTertiary
        }
    }

    private var locationDescription: String {
        switch recorder.authorizationStatus {
        case .authorizedAlways:
            return "Hazır. Arka planda konum takibi açık."
        case .authorizedWhenInUse:
            return "Arka planda kayıt için 'Her Zaman' izni gerekiyor."
        case .denied, .restricted:
            return "Konum izni kapalı. Ayarlar'dan açabilirsiniz."
        default:
            return "Yolculuk kaydı için konumunuza erişmemiz gerekiyor. Önce 'Kullanırken', ardından 'Her Zaman' seçin."
        }
    }

    private var locationButtonTitle: String? {
        switch recorder.authorizationStatus {
        case .notDetermined: return "Konum İzni Ver"
        case .authorizedWhenInUse: return "Her Zaman İzni Ver"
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

    private var notificationStatusText: String {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral: return "Açık"
        case .denied: return "Kapalı"
        default: return "İzin yok"
        }
    }

    private var notificationStatusColor: Color {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral: return Theme.accent
        case .denied: return Theme.red
        default: return Theme.textTertiary
        }
    }

    private var notificationDescription: String {
        switch notificationStatus {
        case .authorized, .provisional, .ephemeral:
            return "Yolculuk bittiğinde özet bildirimi alacaksınız."
        case .denied:
            return "Bildirim izni kapalı. Ayarlar'dan açabilirsiniz."
        default:
            return "Yolculuk bittiğinde özet bildirimi gönderilir; bildirime dokununca özet açılır."
        }
    }

    private var notificationButtonTitle: String? {
        switch notificationStatus {
        case .notDetermined: return "Bildirimleri Aç"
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

    // MARK: Başla

    private var startSection: some View {
        VStack(spacing: 12) {
            Button {
                hasOnboarded = true
            } label: {
                Label("Başla", systemImage: "arrow.right")
            }
            .buttonStyle(PrimaryButtonStyle())

            Button {
                SampleTrips.install()
                hasOnboarded = true
            } label: {
                Label("Örnek verilerle keşfet", systemImage: "sparkles")
            }
            .buttonStyle(SoftButtonStyle(tint: Theme.textPrimary))

            Text("Örnek verileri daha sonra Ayarlar > Veriler bölümünden silebilirsin.")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 2)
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
}
