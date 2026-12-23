import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject private var recorder: TripRecorder
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var config: RemoteConfigService
    @EnvironmentObject private var appModel: AppModel
    @EnvironmentObject private var carPlay: CarPlaySession

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header

                    if let announcement = config.activeAnnouncement {
                        InfoBanner(
                            icon: "megaphone.fill",
                            title: "Duyuru",
                            message: announcement,
                            tint: Theme.amber,
                            actionTitle: "Kapat",
                            action: { config.dismissActiveAnnouncement() }
                        )
                    }

                    if config.config.isUpdateAvailable() {
                        updateCard
                    }

                    heroCard
                    weekCard

                    if let latest = store.latestTrip {
                        lastTripCard(latest)
                    }

                    if config.config.browserEnabled {
                        browserTipCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
            .background(Theme.backgroundGradient.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .refreshable {
                await config.refresh()
            }
            .alert(
                "Seyir",
                isPresented: Binding(
                    get: { recorder.lastMessage != nil },
                    set: { newValue in if !newValue { recorder.dismissMessage() } }
                )
            ) {
                Button("Tamam", role: .cancel) { recorder.dismissMessage() }
            } message: {
                Text(recorder.lastMessage ?? "")
            }
        }
    }

    // MARK: Başlık

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("SEYİR")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .tracking(2.4)
                    .foregroundStyle(Theme.accent)
                Text("\(Formatters.greeting()), sürücü")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Text(Formatters.longDate(Date()))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.14))
                    .frame(width: 46, height: 46)
                Image(systemName: "car.fill")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Theme.accent)
            }
            .overlay(Circle().strokeBorder(Theme.accent.opacity(0.25), lineWidth: 1))
        }
        .padding(.top, 4)
    }

    // MARK: Güncelleme kartı

    private var updateCard: some View {
        let latest = config.config.latestVersion ?? ""
        let message = config.config.updateMessage ?? "Yeni özellikler ve iyileştirmeler içeren bir güncelleme yayında."
        let hasLink = config.config.appStoreLink != nil
        let action: (() -> Void)? = hasLink ? {
            if let url = config.config.appStoreLink {
                UIApplication.shared.open(url)
            }
        } : nil
        return InfoBanner(
            icon: "arrow.down.circle.fill",
            title: "Yeni sürüm mevcut: \(latest)",
            message: message,
            tint: Theme.blue,
            actionTitle: hasLink ? "App Store'da Aç" : nil,
            action: action
        )
    }

    // MARK: CarPlay / canlı kayıt kartı

    private var heroCard: some View {
        let connected = carPlay.isConnected
        let recording = recorder.isRecording
        let tint: Color = connected ? Theme.accent : Theme.textTertiary

        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(tint.opacity(0.15))
                        .frame(width: 46, height: 46)
                    Image(systemName: "car.fill")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(tint)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("CarPlay")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                    HStack(spacing: 7) {
                        if connected {
                            PulseDot(color: Theme.accent, size: 8)
                        } else {
                            Circle().fill(Theme.textTertiary).frame(width: 8, height: 8)
                        }
                        Text(connected ? "Bağlı" : "Bekleniyor")
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.textPrimary)
                    }
                }
                Spacer(minLength: 4)
                StatusPill(
                    text: recording ? "Kayıt açık" : "Kayıt kapalı",
                    color: recording ? Theme.accent : Theme.textSecondary,
                    symbol: recording ? "record.circle.fill" : "pause.circle.fill"
                )
            }

            if recording, let trip = recorder.activeTrip {
                liveSection(trip)
            } else {
                idleSection(connected: connected)
            }

            actionButtons(recording: recording)
        }
        .card(padding: 18)
    }

    private func liveSection(_ trip: Trip) -> some View {
        let elapsed = max(0, recorder.tick.timeIntervalSince(trip.startedAt))
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Image(systemName: trip.source.symbol)
                    .font(.system(size: 10, weight: .bold))
                Text("DEVAM EDEN YOLCULUK • \(trip.source.label.uppercased())")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(1.2)
                Spacer()
            }
            .foregroundStyle(Theme.accent)

            Text(Formatters.clock(elapsed))
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)

            HStack(spacing: 8) {
                liveMetric(icon: "map.fill", title: "Mesafe", value: Formatters.km(trip.distanceMeters), tint: Theme.accent)
                liveMetric(icon: "speedometer", title: "Ort. Hız", value: Formatters.speed(trip.averageSpeedKMH), tint: Theme.amber)
                liveMetric(icon: "bolt.fill", title: "Anlık", value: Formatters.speed(recorder.currentSpeedKMH), tint: Theme.blue)
            }
        }
    }

    private func liveMetric(icon: String, title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(tint)
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.05))
        )
    }

    private func idleSection(connected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(connected ? "CarPlay bağlı" : "CarPlay bekleniyor")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
            Text(idleDescription(connected: connected))
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if connected, !recorder.isAuthorized {
                Button {
                    recorder.requestLocationPermission()
                } label: {
                    Label("Konum İzni Ver", systemImage: "location.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 2)
            }
        }
    }

    private func idleDescription(connected: Bool) -> String {
        guard connected else {
            return "Araç ekranında Seyir'i açtığınızda veya Kısayollar otomasyonu çalıştığında kayıt otomatik başlar. Dilerseniz aşağıdan manuel de başlatabilirsiniz."
        }
        if !recorder.isAuthorized {
            return "Yolculuğu kaydedebilmek için konum izni gerekiyor. İzin verdiğinizde kayıt otomatik olarak başlayacak."
        }
        if !AppSettings.autoRecordCarPlay {
            return "Otomatik kayıt Ayarlar'dan kapatılmış. Aşağıdan manuel başlatabilir veya Ayarlar'dan otomatik kaydı açabilirsiniz."
        }
        if !config.config.carPlayRecordingEnabled {
            return "Uzaktan yapılandırma CarPlay kaydını geçici olarak durdurdu."
        }
        return "Kayıt başlatılıyor… Konum alındığında yolculuk otomatik olarak kaydedilecek."
    }

    private func actionButtons(recording: Bool) -> some View {
        VStack(spacing: 10) {
            if recording {
                Button {
                    recorder.stopManualTrip()
                } label: {
                    Label("Yolculuğu Bitir", systemImage: "stop.fill")
                }
                .buttonStyle(SoftButtonStyle(tint: Theme.red))
            } else {
                Button {
                    recorder.startManualTrip()
                } label: {
                    Label("Manuel Yolculuk Başlat", systemImage: "play.fill")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    // MARK: Haftalık özet

    private var weekCard: some View {
        let weekTrips = TripStatistics.trips(store.trips, in: .week)
        let summary = TripStatistics.summary(for: weekTrips)
        let buckets = TripStatistics.distanceBuckets(for: weekTrips, period: .week)
        let maxKm = max(buckets.map(\.distanceKM).max() ?? 0, 0.1)
        let goal = config.config.weeklyGoalKm
        let todayID = Formatters.isoDay(Date())

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionTitle(title: "Bu Hafta", subtitle: "Son 7 gün")
                Button {
                    appModel.selectedTab = .stats
                } label: {
                    HStack(spacing: 4) {
                        Text("İstatistik")
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                    }
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Formatters.kmValue(summary.totalDistanceKM))
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
                Text("km")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(summary.tripCount) yolculuk")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(Formatters.shortDuration(summary.totalDuration))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(buckets) { bucket in
                    VStack(spacing: 6) {
                        ZStack(alignment: .bottom) {
                            Capsule()
                                .fill(Color.white.opacity(0.05))
                                .frame(height: 58)
                            Capsule()
                                .fill(Theme.accentGradient)
                                .frame(height: max(4, 58 * CGFloat(bucket.distanceKM / maxKm)))
                                .opacity(bucket.distanceKM > 0 ? 1 : 0)
                        }
                        .frame(maxWidth: .infinity)
                        Text(bucket.label)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(bucket.id == todayID ? Theme.accent : Theme.textTertiary)
                    }
                }
            }

            if let goal {
                let progress = min(1, summary.totalDistanceKM / max(goal, 1))
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Haftalık hedef")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                        Spacer()
                        Text("\(Formatters.number(summary.totalDistanceKM, digits: 0)) / \(Formatters.number(goal, digits: 0)) km")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.accent)
                    }
                    ProgressView(value: progress)
                        .tint(Theme.accent)
                }
            }
        }
        .card()
    }

    // MARK: Son yolculuk

    private func lastTripCard(_ trip: Trip) -> some View {
        Button {
            appModel.presentedTrip = TripPresentation(id: trip.id)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Son Yolculuk")
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.textPrimary)
                        Text(Formatters.dateTime(trip.startedAt))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer()
                    HStack(spacing: 8) {
                        if trip.isFavorite {
                            Image(systemName: "star.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Theme.amber)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }

                HStack(spacing: 12) {
                    IconBadge(symbol: trip.source.symbol, tint: trip.source == .carPlay ? Theme.accent : Theme.blue, size: 42)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(trip.displayTitle)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        Text("\(Formatters.km(trip.distanceMeters)) • \(Formatters.shortDuration(trip.duration)) • \(Formatters.speed(trip.averageSpeedKMH))")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 0)
                }
            }
            .card()
        }
        .buttonStyle(.plain)
    }

    // MARK: Tarayıcı ipucu

    private var browserTipCard: some View {
        HStack(spacing: 12) {
            IconBadge(symbol: "globe", tint: Theme.blue, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text("CarPlay'de Tarayıcı")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Text("Araç ekranında Seyir → Tarayıcı sekmesinden web'de arama yapabilir, sayfaları sürücü dostu biçimde okuyabilirsiniz.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.blue.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.blue.opacity(0.22), lineWidth: 1)
        )
    }
}
