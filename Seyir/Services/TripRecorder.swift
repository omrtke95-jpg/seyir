import Foundation
import CoreLocation
import Combine

/// CarPlay oturumu boyunca konumu takip eden, yolculuğu kaydeden ve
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
    private var hasRequestedAlwaysThisSession = false
    private var lastHarshTimestamp = Date.distantPast
    private var lastDraftSavedAt = Date.distantPast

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
    }

    // MARK: CarPlay köprüsü

    /// CarPlay bağlandığında (sahne veya Kısayol otomasyonu) çağrılır.
    func carPlayDidConnect() {
        AppSettings.registerDefaults()
        guard AppSettings.autoRecordCarPlay else { return }
        guard RemoteConfigService.shared.config.carPlayRecordingEnabled else { return }
        guard !isRecording else { return }
        startTrip(source: .carPlay)
    }

    /// CarPlay ayrıldığında çağrılır. Yalnızca CarPlay kaynaklı aktif kaydı bitirir.
    func carPlayDidDisconnect() {
        guard isRecording, activeTrip?.source == .carPlay else { return }
        finishActiveTrip()
    }

    // MARK: Manuel kontrol

    func startManualTrip() {
        guard !isRecording else { return }
        startTrip(source: .manual)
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

    private func startTrip(source: TripSource) {
        AppSettings.registerDefaults()
        guard !isRecording else { return }
        guard CLLocationManager.locationServicesEnabled() else {
            lastMessage = "Konum servisleri kapalı. Ayarlar > Gizlilik > Konum Hizmetleri'ni açın."
            return
        }

        let status = manager.authorizationStatus
        if status == .notDetermined {
            pendingStartSource = source
            manager.requestWhenInUseAuthorization()
            return
        }
        guard status == .authorizedAlways || status == .authorizedWhenInUse else {
            lastMessage = "Konum izni olmadan yolculuk kaydedilemez. Ayarlar'dan konum iznini 'Her Zaman' yapın."
            return
        }

        let trip = Trip(startedAt: Date(), source: source)
        activeTrip = trip
        isRecording = true
        currentSpeedKMH = 0
        lastHarshTimestamp = .distantPast
        lastMessage = nil
        tick = Date()

        startLocationUpdates()
        startTimer()
        saveDraft()

        if status == .authorizedWhenInUse, !hasRequestedAlwaysThisSession {
            hasRequestedAlwaysThisSession = true
            manager.requestAlwaysAuthorization()
        }
    }

    private func finishActiveTrip() {
        guard isRecording, var trip = activeTrip else { return }

        stopLocationUpdates()
        stopTimer()

        let end = Date()
        trip.endedAt = end
        trip.smoothnessScore = Self.score(braking: trip.harshBraking, acceleration: trip.harshAcceleration)
        activeTrip = nil
        isRecording = false
        currentSpeedKMH = 0
        pendingStartSource = nil
        clearDraft()

        // Çok kısa / boş kayıtları çöp veri olarak kaydetme.
        guard trip.points.count >= 2, trip.distanceMeters >= 50, trip.duration >= 8 else {
            lastMessage = "Yolculuk çok kısa olduğu için kaydedilmedi (50 m altı)."
            return
        }

        TripStore.shared.upsert(trip)
        NotificationManager.shared.notifyTripFinished(trip)
        lastMessage = "Yolculuk kaydedildi: \(Formatters.km(trip.distanceMeters)) • \(Formatters.shortDuration(trip.duration))"
        geocodeTrip(id: trip.id)
    }

    private func startLocationUpdates() {
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = AppSettings.distanceFilter
        manager.activityType = .automotiveNavigation
        manager.pausesLocationUpdatesAutomatically = false
        manager.allowsBackgroundLocationUpdates = true
        manager.showsBackgroundLocationIndicator = true
        manager.startUpdatingLocation()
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

    private func timerFired() {
        tick = Date()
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
                if !isRecording { startTrip(source: source) }
            }
            if status == .authorizedWhenInUse, !hasRequestedAlwaysThisSession {
                hasRequestedAlwaysThisSession = true
                manager.requestAlwaysAuthorization()
            } else if status == .authorizedAlways {
                hasRequestedAlwaysThisSession = true
            }
        case .denied, .restricted:
            pendingStartSource = nil
            lastMessage = "Konum izni verilmedi. Yolculuk kaydı için Ayarlar > Seyir > Konum'dan izin verin."
        case .notDetermined:
            break
        @unknown default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard isRecording, var trip = activeTrip else { return }

        var updated = false
        var latestSpeedKMH = currentSpeedKMH

        for location in locations {
            let timestamp = location.timestamp
            // Önbellekten gelen eski veya ileri tarihli konumları atla.
            guard timestamp.timeIntervalSinceNow > -20, timestamp.timeIntervalSinceNow < 5 else { continue }
            let accuracy = location.horizontalAccuracy
            guard accuracy >= 0, accuracy <= 65 else { continue }
            if let last = trip.points.last, timestamp <= last.timestamp { continue }

            var speedMPS = max(0, location.speed)

            if let last = trip.points.last {
                let dt = timestamp.timeIntervalSince(last.timestamp)
                let segment = location.distance(from: last.location)

                if dt > 0 {
                    let impliedSpeed = segment / dt
                    // GPS sıçraması (ışınlanma) ise bu noktayı tamamen atla.
                    if impliedSpeed > 85 { continue }

                    // Mesafe: düşük doğruluklu veya mikro kaymaları sayma.
                    if accuracy <= 50, segment >= 1.5 || dt >= 4 {
                        trip.distanceMeters += segment
                    }

                    // Hız ölçümü yoksa mesafe/zamandan türet.
                    if speedMPS < 0.5, dt > 0.5, impliedSpeed < 80 {
                        speedMPS = impliedSpeed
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
                }

                if speedMPS > trip.maxSpeedMPS, speedMPS <= 75 {
                    trip.maxSpeedMPS = speedMPS
                }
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
