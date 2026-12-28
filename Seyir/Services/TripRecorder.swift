import Foundation
import CoreLocation
import Combine

/// Yolculuk kaydı sırasında konumu takip eden, yolculuğu kaydeden ve
/// arka planda çalışan kayıt motoru.
final class TripRecorder: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = TripRecorder()

    // MARK: Yayınlanan durum

    @Published private(set) var activeTrip: Trip?
    @Published private(set) var isRecording = false
    @Published private(set) var currentSpeedKMH: Double = 0
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var lastMessage: String?
    /// Canlı sayaçları tetikleyen saniyelik zaman damgası.
    @Published private(set) var tick: Date = Date()

    // MARK: Özel durum

    private let manager = CLLocationManager()
    private var timer: Timer?
    private var pendingStartSource: TripSource?
    private var pendingStartAutoStarted = false
    private var hasRequestedAlwaysThisSession = false
    private var lastHarshTimestamp = Date.distantPast
    private var lastDraftSavedAt = Date.distantPast
    private var autoDetectedTrip = false
    private var lastMovementAt: Date?
    private var lastProbeLocation: CLLocation?
    private var lastProbeDate: Date?
    /// Otomatik başlatma için üst üste doğrulanmış eşik üstü konum sayacı.
    private var autoStartCandidateCount = 0
    private var autoStartCandidateLastDate: Date?
    /// Otomatik başlatılan yolculuk bu süre boyunca hareketsiz kalırsa kendiliğinden biter (5 dakika).
    private let autoStopIdleInterval: TimeInterval = 300
    /// Otomatik başlatma eşiği: 20 km/sa.
    private let autoStartSpeedMPS: Double = 20.0 / 3.6

    private let draftURL: URL
    private let draftQueue = DispatchQueue(label: "com.omer.seyir.draft", qos: .utility)

    var isAuthorized: Bool {
        authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse
    }

    var hasFullBackgroundPermission: Bool {
        authorizationStatus == .authorizedAlways
    }

    // MARK: Başlatma

    private override init() {
        AppSettings.registerDefaults()
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let folder = base.appendingPathComponent("Seyir", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        draftURL = folder.appendingPathComponent("active_trip.json")

        super.init()

        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = AppSettings.distanceFilter
        manager.activityType = .automotiveNavigation
        manager.pausesLocationUpdatesAutomatically = false
        authorizationStatus = manager.authorizationStatus

        recoverDraftIfNeeded()
        startIdleMonitoringIfNeeded()
    }

    // MARK: Otomatik sürüş algılama

    /// Ayarlar'daki "Otomatik sürüş algılama" anahtarı değiştiğinde çağrılır.
    func setAutoDetection(enabled: Bool) {
        if enabled {
            if !isRecording {
                if authorizationStatus == .authorizedWhenInUse {
                    manager.requestAlwaysAuthorization()
                }
                startIdleMonitoringIfNeeded()
            }
        } else if !isRecording {
            manager.stopUpdatingLocation()
            manager.stopMonitoringSignificantLocationChanges()
            lastProbeLocation = nil
            lastProbeDate = nil
            autoStartCandidateCount = 0
            autoStartCandidateLastDate = nil
        }
        lastMessage = nil
    }

    /// Kayıt yokken düşük güçlü konum takibi: hız 20 km/sa üstüne çıkınca kayıt otomatik başlar.
    private func startIdleMonitoringIfNeeded() {
        guard AppSettings.autoDetectDrives, !isRecording, isAuthorized else { return }
        manager.stopUpdatingLocation()
        // 100 m / 80 m filtre çok kaba kalıyordu; ilk hareket güncellemesi 30-40 km/sa'te geliyordu.
        // 10 m doğruluk ve 5 m filtre ile araç 20 km/sa'e ulaştığı anda algılanır.
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 5
        manager.activityType = .otherNavigation
        // Duraklatma kapalı: iOS park hâlindeyken güncellemeleri duraklatırsa hareket başladığında
        // uygulama açılana kadar kayıt başlamayabiliyor.
        manager.pausesLocationUpdatesAutomatically = false
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = false
        manager.startUpdatingLocation()
        // Sistem uygulamayı askıya alır veya sonlandırırsa bile önemli konum değişikliği
        // (hücre kulesi/Wi-Fi değişimi, ~500 m hareket) uygulamayı arka planda uyandırır.
        // Aksi halde sabit park hâlindeyken uygulama öldürülürse sürüş hiç algılanmaz.
        if manager.authorizationStatus == .authorizedAlways {
            manager.startMonitoringSignificantLocationChanges()
        }
    }

    /// Askıya alınmış/uyandırılmış uygulamada boşta izlemeyi yeniden etkinleştirir.
    private func ensureIdleMonitoringActive() {
        guard AppSettings.autoDetectDrives, !isRecording, isAuthorized else { return }
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 5
        manager.activityType = .otherNavigation
        manager.pausesLocationUpdatesAutomatically = false
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = false
        if manager.authorizationStatus == .authorizedAlways {
            manager.startMonitoringSignificantLocationChanges()
        }
        manager.startUpdatingLocation()
    }

    // MARK: Başlatma (uygulama içi / Kısayol URL'leri)

    /// Uygulama içindeki "Yolculuğu Başlat" düğmesi.
    func startManualTrip() {
        guard !isRecording else { return }
        startTrip(source: .manual)
    }

    /// `seyir://start` Kısayol adresiyle başlatılan yolculuk.
    /// Kaynak etiketi "Otomatik" kalır ama otomatik sürüş algılaması sayılmaz; bu yüzden
    /// 5 dakikalık otomatik bitirme kuralına ve taslak kurtarma sonrası otomatik bitirmeye girmez.
    func startTriggeredTrip() {
        guard !isRecording else { return }
        startTrip(source: .automatic, autoStarted: false)
    }

    func stopManualTrip() {
        guard isRecording else { return }
        finishActiveTrip()
    }

    func dismissMessage() {
        lastMessage = nil
    }

    /// Konum izni ister; When In Use verilmişse Her Zaman'a yükseltmeyi dener.
    func requestLocationPermission() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse:
            manager.requestAlwaysAuthorization()
        default:
            break
        }
    }

    // MARK: Kayıt başlatma / bitirme

    private func startTrip(source: TripSource, autoStarted: Bool = false) {
        AppSettings.registerDefaults()
        guard !isRecording else { return }
        guard CLLocationManager.locationServicesEnabled() else {
            lastMessage = "Konum servisleri kapalı. Ayarlar > Gizlilik > Konum Hizmetleri'ni açın."
            return
        }

        let status = manager.authorizationStatus
        if status == .notDetermined {
            pendingStartSource = source
            pendingStartAutoStarted = autoStarted
            manager.requestWhenInUseAuthorization()
            return
        }
        guard status == .authorizedAlways || status == .authorizedWhenInUse else {
            lastMessage = "Konum izni olmadan yolculuk kaydedilemez. Ayarlar'dan konum iznini 'Her Zaman' yapın."
            return
        }

        let trip = Trip(startedAt: Date(), source: source, autoStarted: autoStarted)
        activeTrip = trip
        isRecording = true
        autoDetectedTrip = autoStarted
        autoStartCandidateCount = 0
        autoStartCandidateLastDate = nil
        currentSpeedKMH = 0
        lastHarshTimestamp = .distantPast
        lastMovementAt = Date()
        lastMessage = nil
        tick = Date()

        startLocationUpdates()
        startTimer()
        saveDraft()
        if autoStarted {
            NotificationManager.shared.notifyTripStarted(trip)
        }

        if status == .authorizedWhenInUse, !hasRequestedAlwaysThisSession {
            hasRequestedAlwaysThisSession = true
            manager.requestAlwaysAuthorization()
        }
    }

    private func finishActiveTrip(endedAt overrideEnd: Date? = nil) {
        guard isRecording, var trip = activeTrip else { return }

        stopLocationUpdates()
        stopTimer()

        // Otomatik bitişte gerçek bitiş anı son hareket + 5 dk'dır; uygulama geç uyanırsa
        // aradaki boş zaman yolculuk süresine eklenmez.
        let end = overrideEnd ?? Date()
        trip.endedAt = max(trip.startedAt, end)
        trip.smoothnessScore = Self.score(braking: trip.harshBraking, acceleration: trip.harshAcceleration)
        activeTrip = nil
        isRecording = false
        currentSpeedKMH = 0
        pendingStartSource = nil
        pendingStartAutoStarted = false
        autoDetectedTrip = false
        autoStartCandidateCount = 0
        autoStartCandidateLastDate = nil
        lastMovementAt = nil
        clearDraft()

        // Çok kısa / boş kayıtları çöp veri olarak kaydetme.
        guard trip.points.count >= 2, trip.distanceMeters >= 50, trip.duration >= 8 else {
            lastMessage = "Yolculuk çok kısa olduğu için kaydedilmedi (50 m altı)."
            startIdleMonitoringIfNeeded()
            return
        }

        TripStore.shared.upsert(trip)
        NotificationManager.shared.notifyTripFinished(trip)
        lastMessage = "Yolculuk kaydedildi: \(Formatters.km(trip.distanceMeters)) • \(Formatters.shortDuration(trip.duration))"
        geocodeTrip(id: trip.id)
        startIdleMonitoringIfNeeded()
    }

    private func startLocationUpdates() {
        manager.desiredAccuracy = kCLLocationAccuracyBest
        // Kayıt sırasında mesafe filtresi kapalı: araç durduğunda da güncellemeler gelsin,
        // böylece 5 dakikalık hareketsizlik sayacı arka planda işleyebilsin.
        manager.distanceFilter = kCLDistanceFilterNone
        manager.activityType = .automotiveNavigation
        manager.pausesLocationUpdatesAutomatically = false
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
        // Kayıt sırasında sistem uygulamayı sonlandırırsa bile hareketle yeniden uyanabilmesi için.
        if manager.authorizationStatus == .authorizedAlways {
            manager.startMonitoringSignificantLocationChanges()
        }
    }

    private func stopLocationUpdates() {
        manager.stopUpdatingLocation()
    }

    private func startTimer() {
        stopTimer()
        let newTimer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.timerFired()
        }
        newTimer.tolerance = 0.15
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    /// Otomatik başlatılan yolculuk 5 dakikadır hareketsizse bitirir.
    /// Bitiş zamanı, geç uyanma durumunda bile son hareket + 5 dakika olarak sınırlanır.
    @discardableResult
    private func finishAutoTripIfIdle() -> Bool {
        guard autoDetectedTrip, AppSettings.autoDetectDrives, isRecording else { return false }
        let lastMove = lastMovementAt ?? Date()
        let idleEnd = lastMove.addingTimeInterval(autoStopIdleInterval)
        guard Date() >= idleEnd else { return false }
        finishActiveTrip(endedAt: idleEnd)
        return true
    }

    private func timerFired() {
        tick = Date()
        if finishAutoTripIfIdle() { return }
        if isRecording, Date().timeIntervalSince(lastDraftSavedAt) >= 5 {
            saveDraft()
        }
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        authorizationStatus = status

        switch status {
        case .authorizedAlways, .authorizedWhenInUse:
            if let source = pendingStartSource {
                pendingStartSource = nil
                let autoStarted = pendingStartAutoStarted
                pendingStartAutoStarted = false
                if !isRecording { startTrip(source: source, autoStarted: autoStarted) }
            }
            if status == .authorizedWhenInUse, !hasRequestedAlwaysThisSession {
                hasRequestedAlwaysThisSession = true
                manager.requestAlwaysAuthorization()
            } else if status == .authorizedAlways {
                hasRequestedAlwaysThisSession = true
            }
            if !isRecording {
                startIdleMonitoringIfNeeded()
            }
        case .denied, .restricted:
            pendingStartSource = nil
            pendingStartAutoStarted = false
            lastMessage = "Konum izni verilmedi. Yolculuk kaydı için Ayarlar > Seyir > Konum'dan izin verin."
        case .notDetermined:
            break
        @unknown default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard isRecording, var trip = activeTrip else {
            if !isRecording {
                evaluateAutoStart(from: locations)
            }
            return
        }

        // Konum güncellemeleri arka planda da akmaya devam ettiği için hareketsizlik
        // sayacını burada da kontrol et; ana RunLoop zamanlayıcısı gecikse bile yolculuk biter.
        if finishAutoTripIfIdle() { return }

        var updated = false
        var latestSpeedKMH = currentSpeedKMH

        for location in locations {
            let timestamp = location.timestamp
            // Önbellekten gelen eski veya ileri tarihli konumları atla.
            guard timestamp.timeIntervalSinceNow > -20, timestamp.timeIntervalSinceNow < 5 else { continue }
            let accuracy = location.horizontalAccuracy
            guard accuracy >= 0, accuracy <= 65 else { continue }
            if let last = trip.points.last, timestamp <= last.timestamp { continue }

            var speedMPS = location.speed
            if !speedMPS.isFinite || speedMPS < 0 { speedMPS = -1 }

            if let last = trip.points.last {
                let dt = timestamp.timeIntervalSince(last.timestamp)
                let segment = location.distance(from: last.location)
                guard dt > 0 else { continue }
                let impliedSpeed = segment / dt

                // GPS sıçraması (ışınlanma) ise bu noktayı tamamen atla.
                if impliedSpeed > Trip.maxPlausibleSpeedMPS { continue }

                // Hız ölçümü yoksa veya makul değilse mesafe/zamandan türet.
                if speedMPS < 0 || speedMPS > Trip.maxPlausibleSpeedMPS {
                    speedMPS = min(impliedSpeed, Trip.maxPlausibleSpeedMPS)
                } else if dt >= 0.8, speedMPS > impliedSpeed * 1.8 + 8.0, impliedSpeed < 40 {
                    // Koordinat ilerlemesiyle çelişen tek noktalık hız sıçramasında türetilen hızı kullan.
                    speedMPS = impliedSpeed
                }
                speedMPS = max(0, min(speedMPS, Trip.maxPlausibleSpeedMPS))

                // Mesafe: düşük doğruluklu veya mikro kaymaları sayma.
                if accuracy <= 50, (segment >= 1.5 || dt >= 4) {
                    trip.distanceMeters += segment
                }

                // Sert fren / sert ivmelenme analizi (4 saniye debounce).
                if dt >= 0.3, dt <= 6, timestamp.timeIntervalSince(lastHarshTimestamp) > 4 {
                    let acceleration = (speedMPS - last.speedMPS) / dt
                    if acceleration <= -3.2, last.speedMPS > 8.0 {
                        trip.harshBraking += 1
                        lastHarshTimestamp = timestamp
                    } else if acceleration >= 3.2, speedMPS > 3.0 {
                        trip.harshAcceleration += 1
                        lastHarshTimestamp = timestamp
                    }
                }

                if speedMPS > trip.maxSpeedMPS {
                    trip.maxSpeedMPS = speedMPS
                }
            } else {
                // İlk nokta: hız yoksa 0 kabul et; makul olmayan hız/konumla başlamayı reddet.
                if speedMPS > Trip.maxPlausibleSpeedMPS { continue }
                if speedMPS < 0 { speedMPS = 0 }
                if speedMPS > trip.maxSpeedMPS { trip.maxSpeedMPS = speedMPS }
            }

            let point = TripPoint(
                latitude: location.coordinate.latitude,
                longitude: location.coordinate.longitude,
                altitude: location.altitude,
                timestamp: timestamp,
                speedMPS: speedMPS,
                horizontalAccuracy: accuracy,
                course: location.course >= 0 ? location.course : 0
            )
            trip.points.append(point)
            if speedMPS > 1.5 {
                lastMovementAt = Date()
            }
            latestSpeedKMH = speedMPS * 3.6
            updated = true
        }

        guard updated else { return }

        trip.smoothnessScore = Self.score(braking: trip.harshBraking, acceleration: trip.harshAcceleration)
        activeTrip = trip
        currentSpeedKMH = latestSpeedKMH
        tick = Date()

        if Date().timeIntervalSince(lastDraftSavedAt) >= 5 {
            saveDraft()
        }
    }

    /// Kayıt yokken gelen konumlara göre sürüş başladı mı diye bakar (20 km/sa eşiği).
    private func evaluateAutoStart(from locations: [CLLocation]) {
        guard AppSettings.autoDetectDrives, !isRecording else { return }

        // Sistem tarafından askıya alınıp önemli konum değişikliğiyle uyandırıldıysak
        // (uzun aradan sonra kaba doğruluklu konum) hassas takibi yeniden başlat.
        let cameFromBackground: Bool
        if let lastArrival = lastProbeDate {
            cameFromBackground = Date().timeIntervalSince(lastArrival) > 60
        } else {
            cameFromBackground = true
        }
        let hasCoarseLocation = locations.contains { $0.horizontalAccuracy > 60 }
        if cameFromBackground || hasCoarseLocation {
            ensureIdleMonitoringActive()
        }

        let fresh = locations.filter { location in
            let age = -location.timestamp.timeIntervalSinceNow
            return age >= -5 && age <= 30 && location.horizontalAccuracy >= 0 && location.horizontalAccuracy <= 60
        }
        guard !fresh.isEmpty else { return }

        for location in fresh {
            var speedMPS = location.speed
            if !speedMPS.isFinite || speedMPS < 0 { speedMPS = -1 }

            if let previous = lastProbeLocation, let previousDate = lastProbeDate {
                let dt = location.timestamp.timeIntervalSince(previousDate)
                if dt >= 1, dt <= 300 {
                    let implied = location.distance(from: previous) / dt
                    if speedMPS < 0 {
                        speedMPS = implied
                    } else if speedMPS < 1.0, implied >= 1.0 {
                        speedMPS = implied
                    } else if speedMPS > Trip.maxPlausibleSpeedMPS {
                        speedMPS = implied
                    }
                }
            }

            guard speedMPS >= 0, speedMPS <= Trip.maxPlausibleSpeedMPS else { continue }
            lastProbeLocation = location
            lastProbeDate = location.timestamp

            if speedMPS >= autoStartSpeedMPS {
                // Tek GPS örneğiyle yanlış başlatmayı önlemek için üst üste 2 geçerli ölçüm iste.
                if let lastCandidate = autoStartCandidateLastDate,
                   location.timestamp.timeIntervalSince(lastCandidate) >= 0,
                   location.timestamp.timeIntervalSince(lastCandidate) <= 15 {
                    autoStartCandidateCount += 1
                } else {
                    autoStartCandidateCount = 1
                }
                autoStartCandidateLastDate = location.timestamp
                guard autoStartCandidateCount >= 2 else { continue }
            } else {
                autoStartCandidateCount = 0
                autoStartCandidateLastDate = nil
                continue
            }

            startTrip(source: .automatic, autoStarted: true)
            if isRecording, activeTrip?.source == .automatic {
                lastMovementAt = Date()
                lastMessage = nil
            }
            return
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard isRecording else { return }
        if let clError = error as? CLError, clError.code == .locationUnknown {
            return // Geçici; bir sonraki güncellemede düzelir.
        }
        if let clError = error as? CLError, clError.code == .denied {
            lastMessage = "Konum erişimi reddedildi."
        }
    }

    // MARK: Puanlama

    static func score(braking: Int, acceleration: Int) -> Int {
        let raw = 100 - braking * 7 - acceleration * 4
        return max(40, min(100, raw))
    }

    // MARK: Taslak (crash-safe) kayıt

    private func saveDraft() {
        guard let trip = activeTrip, let data = try? JSONEncoder().encode(trip) else { return }
        lastDraftSavedAt = Date()
        let url = draftURL
        draftQueue.async {
            try? data.write(to: url, options: .atomic)
        }
    }

    private func clearDraft() {
        let url = draftURL
        draftQueue.async {
            try? FileManager.default.removeItem(at: url)
        }
    }

    /// Uygulama kayıt sırasında kapatıldıysa taslağı kurtarır.
    private func recoverDraftIfNeeded() {
        guard let data = try? Data(contentsOf: draftURL),
              let draft = try? JSONDecoder().decode(Trip.self, from: data) else { return }

        let lastPointDate = draft.points.last?.timestamp ?? draft.startedAt
        let age = Date().timeIntervalSince(lastPointDate)

        if age < 120 {
            // Taze taslak: kayda devam et.
            var trip = draft
            trip.endedAt = nil
            activeTrip = trip
            isRecording = true
            autoDetectedTrip = trip.autoStarted
            lastMovementAt = Date()
            startLocationUpdates()
            startTimer()
        } else {
            // Eski taslak: yolculuğu son konum zamanıyla kapat ve kaydet.
            var trip = draft
            trip.endedAt = lastPointDate
            trip.smoothnessScore = Self.score(braking: trip.harshBraking, acceleration: trip.harshAcceleration)
            if trip.points.count >= 2, trip.distanceMeters >= 50 {
                TripStore.shared.upsert(trip)
                NotificationManager.shared.notifyTripFinished(trip)
                lastMessage = "Yarım kalan yolculuk kurtarıldı: \(Formatters.km(trip.distanceMeters))"
                geocodeTrip(id: trip.id)
            }
            clearDraft()
        }
    }

    // MARK: Ters coğrafi kodlama (yer adları)

    private func geocodeTrip(id: UUID) {
        guard let trip = TripStore.shared.trip(id: id),
              let first = trip.points.first,
              let last = trip.points.last else { return }

        let startLocation = CLLocation(latitude: first.latitude, longitude: first.longitude)
        let endLocation = CLLocation(latitude: last.latitude, longitude: last.longitude)

        Task {
            let geocoder = CLGeocoder()
            var startName: String?
            var endName: String?

            do {
                let placemarks = try await geocoder.reverseGeocodeLocation(startLocation)
                startName = Self.placeName(from: placemarks.first)
            } catch {
                startName = nil
            }

            try? await Task.sleep(nanoseconds: 350_000_000)

            do {
                let placemarks = try await geocoder.reverseGeocodeLocation(endLocation)
                endName = Self.placeName(from: placemarks.first)
            } catch {
                endName = nil
            }

            guard startName != nil || endName != nil else { return }
            await MainActor.run {
                TripStore.shared.update(id: id) { stored in
                    if let startName, stored.startPlaceName == nil {
                        stored.startPlaceName = startName
                    }
                    if let endName, stored.endPlaceName == nil {
                        stored.endPlaceName = endName
                    }
                }
            }
        }
    }

    private static func placeName(from placemark: CLPlacemark?) -> String? {
        guard let placemark else { return nil }
        let candidates = [
            placemark.subAdministrativeArea, // ilçe
            placemark.locality,             // şehir
            placemark.administrativeArea,   // il
            placemark.name
        ]
        for candidate in candidates {
            if let value = candidate?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
                return value
            }
        }
        return nil
    }
}
