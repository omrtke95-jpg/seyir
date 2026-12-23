import Foundation
import CarPlay
import UIKit
import Combine

/// CarPlay sekme çubuğunu, canlı kayıt ekranını, son yolculukları ve istatistikleri yönetir.
@MainActor
final class CarPlayCoordinator: NSObject {
    private let interfaceController: CPInterfaceController
    private let browser: CarPlayBrowserController
    private let tripsTab: CPListTemplate
    private let statsTab: CPListTemplate
    private var tabBar: CPTabBarTemplate!
    private var cancellables = Set<AnyCancellable>()
    private var lastLiveRefresh = Date.distantPast

    init(interfaceController: CPInterfaceController) {
        self.interfaceController = interfaceController
        self.browser = CarPlayBrowserController(interfaceController: interfaceController)
        self.tripsTab = CPListTemplate(title: "Seyir", sections: [])
        self.statsTab = CPListTemplate(title: "İstatistik", sections: [])
        super.init()

        tripsTab.tabTitle = "Seyir"
        tripsTab.tabImage = UIImage(systemName: "car.fill")
        browser.homeTemplate.tabTitle = "Tarayıcı"
        browser.homeTemplate.tabImage = UIImage(systemName: "globe")
        statsTab.tabTitle = "İstatistik"
        statsTab.tabImage = UIImage(systemName: "chart.bar.fill")

        tabBar = CPTabBarTemplate(templates: [tripsTab, browser.homeTemplate, statsTab])

        bind()
        refreshTrips()
        refreshStats()
    }

    func makeRootTemplate() -> CPTemplate {
        tabBar
    }

    func invalidate() {
        cancellables.forEach { $0.cancel() }
        cancellables.removeAll()
    }

    // MARK: Veri bağlantıları

    private func bind() {
        let recorder = TripRecorder.shared
        let store = TripStore.shared
        let session = CarPlaySession.shared
        let remote = RemoteConfigService.shared

        recorder.$activeTrip
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor in self?.refreshTrips() }
            }
            .store(in: &cancellables)

        recorder.$isRecording
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor in self?.refreshTrips() }
            }
            .store(in: &cancellables)

        recorder.$authorizationStatus
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor in self?.refreshTrips() }
            }
            .store(in: &cancellables)

        // Kayıt sürerken canlı sayaç ve mesafeyi periyodik olarak tazele.
        recorder.$tick
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor in self?.tickRefresh() }
            }
            .store(in: &cancellables)

        session.$isConnected
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor in self?.refreshTrips() }
            }
            .store(in: &cancellables)

        store.$trips
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.refreshTrips()
                    self?.refreshStats()
                }
            }
            .store(in: &cancellables)

        remote.$config
            .receive(on: RunLoop.main)
            .sink { [weak self] config in
                Task { @MainActor in self?.browser.applyConfig(config) }
            }
            .store(in: &cancellables)
    }

    private func tickRefresh() {
        let recorder = TripRecorder.shared
        guard recorder.isRecording else { return }
        let now = Date()
        guard now.timeIntervalSince(lastLiveRefresh) >= 2.5 else { return }
        lastLiveRefresh = now
        refreshTrips()
    }

    // MARK: "Seyir" sekmesi

    private func refreshTrips() {
        tripsTab.updateSections([liveSection(), recentSection()])
    }

    private func liveSection() -> CPListSection {
        let recorder = TripRecorder.shared
        var items: [CPListItem] = []
        var header = "DURUM"

        if let trip = recorder.activeTrip, recorder.isRecording {
            header = "DEVAM EDEN YOLCULUK"
            let elapsed = max(0, Date().timeIntervalSince(trip.startedAt))
            items = [
                makeItem("Süre", Formatters.clock(elapsed), symbol: "clock.fill", accessory: .none),
                makeItem("Mesafe", Formatters.km(trip.distanceMeters), symbol: "map.fill", accessory: .none),
                makeItem("Ortalama Hız", Formatters.speed(trip.averageSpeedKMH), symbol: "speedometer", accessory: .none),
                makeItem("Anlık Hız", Formatters.speed(recorder.currentSpeedKMH), symbol: "bolt.fill", accessory: .none)
            ]
        } else {
            let text: (String, String)
            if CarPlaySession.shared.isConnected {
                if !recorder.isAuthorized {
                    text = ("Konum izni gerekli", "Telefondan Seyir'e konum izni verin")
                } else if !AppSettings.autoRecordCarPlay {
                    text = ("Otomatik kayıt kapalı", "Telefondaki Seyir > Ayarlar'dan açabilirsiniz")
                } else if !RemoteConfigService.shared.config.carPlayRecordingEnabled {
                    text = ("Kayıt geçici olarak durduruldu", "Uzaktan yapılandırma tarafından kapatıldı")
                } else {
                    text = ("Kayıt başlatılıyor…", "Konum alındığında yolculuk otomatik başlar")
                }
            } else {
                text = ("Kayıt kapalı", "CarPlay bağlanınca veya telefondan başlatınca açılır")
            }
            items = [makeItem(text.0, text.1, symbol: "car.fill", accessory: .none)]
        }

        return CPListSection(items: items, header: header, sectionIndexTitle: nil)
    }

    private func recentSection() -> CPListSection {
        let trips = Array(TripStore.shared.completedTrips.prefix(6))
        var items: [CPListItem] = []

        if trips.isEmpty {
            items = [
                makeItem(
                    "Henüz yolculuk yok",
                    "İlk yolculuğun tamamlandığında burada görünecek",
                    symbol: "clock.arrow.circlepath",
                    accessory: .none
                )
            ]
        } else {
            for trip in trips {
                let item = makeItem(
                    trip.displayTitle,
                    "\(Formatters.shortDate(trip.startedAt)) • \(Formatters.km(trip.distanceMeters)) • \(Formatters.shortDuration(trip.duration))",
                    symbol: trip.isFavorite ? "star.fill" : "flag.checkered",
                    accessory: .disclosureIndicator
                )
                let id = trip.id
                item.handler = { [weak self] _, completion in
                    completion()
                    Task { @MainActor in self?.showTripSummary(id: id) }
                }
                items.append(item)
            }
        }

        return CPListSection(items: items, header: "SON YOLCULUKLAR", sectionIndexTitle: nil)
    }

    private func showTripSummary(id: UUID) {
        guard let trip = TripStore.shared.trip(id: id) else { return }
        let items: [CPInformationItem] = [
            CPInformationItem(title: "Mesafe", detail: Formatters.km(trip.distanceMeters)),
            CPInformationItem(title: "Süre", detail: Formatters.shortDuration(trip.duration)),
            CPInformationItem(title: "Ortalama Hız", detail: Formatters.speed(trip.averageSpeedKMH)),
            CPInformationItem(title: "Maksimum Hız", detail: Formatters.speed(trip.maxSpeedKMH)),
            CPInformationItem(title: "Pürüzsüzlük", detail: "\(trip.smoothnessScore) / 100 • \(trip.scoreLabel)"),
            CPInformationItem(
                title: "Tarih",
                detail: "\(Formatters.shortDate(trip.startedAt)) • \(Formatters.time(trip.startedAt)) – \(Formatters.time(trip.endedAt ?? trip.startedAt))"
            )
        ]
        let template = CPInformationTemplate(title: trip.displayTitle, layout: .twoColumn, items: items, actions: [])
        interfaceController.pushTemplate(template, animated: true, completion: nil)
    }

    // MARK: "İstatistik" sekmesi

    private func refreshStats() {
        let allTrips = TripStore.shared.trips
        let week = TripStatistics.summary(for: TripStatistics.trips(allTrips, in: .week))
        let month = TripStatistics.summary(for: TripStatistics.trips(allTrips, in: .month))
        let all = TripStatistics.summary(for: allTrips)

        statsTab.updateSections([
            statsSection(title: "BU HAFTA", summary: week),
            statsSection(title: "BU AY", summary: month),
            statsSection(title: "TÜM ZAMANLAR", summary: all)
        ])
    }

    private func statsSection(title: String, summary: StatsSummary) -> CPListSection {
        if summary.tripCount == 0 {
            let item = makeItem(
                "Henüz yolculuk yok",
                "Tamamlanan yolculuklar burada özetlenir",
                symbol: "chart.bar",
                accessory: .none
            )
            return CPListSection(items: [item], header: title, sectionIndexTitle: nil)
        }
        let items: [CPListItem] = [
            makeItem(
                "Mesafe",
                "\(Formatters.km(summary.totalDistanceKM * 1000)) • \(summary.tripCount) yolculuk",
                symbol: "map.fill",
                accessory: .none
            ),
            makeItem(
                "Süre",
                "\(Formatters.shortDuration(summary.totalDuration)) • ort. \(Formatters.speed(summary.averageSpeedKMH))",
                symbol: "clock.fill",
                accessory: .none
            ),
            makeItem(
                "Sürüş Puanı",
                "\(summary.averageScore) / 100 • \(summary.totalHarshEvents) sert manevra",
                symbol: "leaf.fill",
                accessory: .none
            )
        ]
        return CPListSection(items: items, header: title, sectionIndexTitle: nil)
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
