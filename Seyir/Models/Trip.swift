import Foundation
import CoreLocation

// MARK: - Kayıt kaynağı

enum TripSource: String, Codable, Hashable {
    case automatic = "automatic"
    case manual = "manual"
    case demo = "demo"

    /// Eski kayıtlardaki `carplay` değeri (ve bilinmeyen değerler) manuel/otomatik olarak okunur.
    init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self))?.lowercased() ?? ""
        switch raw {
        case "automatic", "carplay": self = .automatic
        case "demo": self = .demo
        default: self = .manual
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    var label: String {
        switch self {
        case .automatic: return "Otomatik"
        case .manual: return "Manuel"
        case .demo: return "Örnek"
        }
    }

    var symbol: String {
        switch self {
        case .automatic: return "car.fill"
        case .manual: return "hand.tap.fill"
        case .demo: return "sparkles"
        }
    }
}

// MARK: - Konum noktası

struct TripPoint: Codable, Hashable {
    let latitude: Double
    let longitude: Double
    let altitude: Double
    let timestamp: Date
    /// Anlık hız (m/s). Negatifse 0 kabul edilir.
    let speedMPS: Double
    let horizontalAccuracy: Double
    let course: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var speedKMH: Double { max(0, speedMPS) * 3.6 }

    var location: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }
}

// MARK: - Yolculuk

struct Trip: Codable, Identifiable, Hashable {
    let id: UUID
    var startedAt: Date
    var endedAt: Date?
    var points: [TripPoint]
    var distanceMeters: Double
    var maxSpeedMPS: Double
    var source: TripSource
    var startPlaceName: String?
    var endPlaceName: String?
    var note: String?
    var isFavorite: Bool
    var harshBraking: Int
    var harshAcceleration: Int
    var smoothnessScore: Int
    var isSample: Bool
    /// Otomatik sürüş algılamasıyla mı başlatıldı? (Kısayol `seyir://start` ve manuel başlatmada false.)
    var autoStarted: Bool

    init(
        id: UUID = UUID(),
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        points: [TripPoint] = [],
        distanceMeters: Double = 0,
        maxSpeedMPS: Double = 0,
        source: TripSource = .manual,
        startPlaceName: String? = nil,
        endPlaceName: String? = nil,
        note: String? = nil,
        isFavorite: Bool = false,
        harshBraking: Int = 0,
        harshAcceleration: Int = 0,
        smoothnessScore: Int = 100,
        isSample: Bool = false,
        autoStarted: Bool = false
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.points = points
        self.distanceMeters = distanceMeters
        self.maxSpeedMPS = maxSpeedMPS
        self.source = source
        self.startPlaceName = startPlaceName
        self.endPlaceName = endPlaceName
        self.note = note
        self.isFavorite = isFavorite
        self.harshBraking = harshBraking
        self.harshAcceleration = harshAcceleration
        self.smoothnessScore = smoothnessScore
        self.isSample = isSample
        self.autoStarted = autoStarted
    }

    // Eski sürüm yedekleriyle uyumluluk için
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        startedAt = try c.decodeIfPresent(Date.self, forKey: .startedAt) ?? Date()
        endedAt = try c.decodeIfPresent(Date.self, forKey: .endedAt)
        points = try c.decodeIfPresent([TripPoint].self, forKey: .points) ?? []
        distanceMeters = try c.decodeIfPresent(Double.self, forKey: .distanceMeters) ?? 0
        maxSpeedMPS = try c.decodeIfPresent(Double.self, forKey: .maxSpeedMPS) ?? 0
        source = try c.decodeIfPresent(TripSource.self, forKey: .source) ?? .manual
        startPlaceName = try c.decodeIfPresent(String.self, forKey: .startPlaceName)
        endPlaceName = try c.decodeIfPresent(String.self, forKey: .endPlaceName)
        note = try c.decodeIfPresent(String.self, forKey: .note)
        isFavorite = try c.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
        harshBraking = try c.decodeIfPresent(Int.self, forKey: .harshBraking) ?? 0
        harshAcceleration = try c.decodeIfPresent(Int.self, forKey: .harshAcceleration) ?? 0
        smoothnessScore = try c.decodeIfPresent(Int.self, forKey: .smoothnessScore) ?? 100
        isSample = try c.decodeIfPresent(Bool.self, forKey: .isSample) ?? false
        autoStarted = try c.decodeIfPresent(Bool.self, forKey: .autoStarted) ?? (source == .automatic)
    }
}

// MARK: - Hesaplanan değerler

extension Trip {
    var isCompleted: Bool { endedAt != nil }

    /// Tamamlanmışsa bitişe, devam ediyorsa son konum zamanına göre süre.
    var duration: TimeInterval {
        let end = endedAt ?? points.last?.timestamp ?? startedAt
        return max(0, end.timeIntervalSince(startedAt))
    }

    var distanceKM: Double { distanceMeters / 1000 }

    var averageSpeedKMH: Double {
        duration > 0 ? (distanceMeters / duration) * 3.6 : 0
    }

    var maxSpeedKMH: Double { max(0, maxSpeedMPS) * 3.6 }

    /// GPS sıçramalarını ayıklamak için makul üst hız (~198 km/sa).
    static let maxPlausibleSpeedMPS: Double = 55.0

    /// Eski kayıtlardaki GPS sıçramalarını (ör. 262 km/sa) temizler; mesafe, maksimum hız,
    /// sert sürüş sayıları ve puanı kalan geçerli noktalardan yeniden hesaplar.
    func sanitizedForGPSOutliers() -> Trip {
        var kept: [TripPoint] = []
        var removedAny = false

        for point in points {
            if let last = kept.last {
                let dt = point.timestamp.timeIntervalSince(last.timestamp)
                if dt <= 0 {
                    removedAny = true
                    continue
                }
                let impliedSpeed = point.location.distance(from: last.location) / dt
                if impliedSpeed > Self.maxPlausibleSpeedMPS {
                    removedAny = true
                    continue
                }
            }
            kept.append(point)
        }

        let hasInvalidPointSpeed = points.contains { !$0.speedMPS.isFinite || $0.speedMPS > Self.maxPlausibleSpeedMPS }
        let hasImplausibleSpeed = hasInvalidPointSpeed || maxSpeedMPS > Self.maxPlausibleSpeedMPS
        guard removedAny || hasImplausibleSpeed else { return self }

        var trip = self
        trip.points = kept

        var distance = 0.0
        var maxSpeed = 0.0
        var braking = 0
        var acceleration = 0
        var lastHarsh = Date.distantPast

        for (index, point) in kept.enumerated() {
            let speed = point.speedMPS.isFinite ? max(0, min(point.speedMPS, Self.maxPlausibleSpeedMPS)) : 0
            if speed > maxSpeed { maxSpeed = speed }
            guard index > 0 else { continue }

            let previous = kept[index - 1]
            let dt = point.timestamp.timeIntervalSince(previous.timestamp)
            guard dt > 0 else { continue }
            let segment = point.location.distance(from: previous.location)

            if point.horizontalAccuracy <= 50, (segment >= 1.5 || dt >= 4) {
                distance += segment
            }

            if dt >= 0.3, dt <= 6, point.timestamp.timeIntervalSince(lastHarsh) > 4 {
                let previousSpeed = previous.speedMPS.isFinite
                    ? max(0, min(previous.speedMPS, Self.maxPlausibleSpeedMPS))
                    : 0
                let accel = (speed - previousSpeed) / dt
                if accel <= -3.2, previousSpeed > 8.0 {
                    braking += 1
                    lastHarsh = point.timestamp
                } else if accel >= 3.2, speed > 3.0 {
                    acceleration += 1
                    lastHarsh = point.timestamp
                }
            }
        }

        trip.distanceMeters = distance
        trip.maxSpeedMPS = maxSpeed
        trip.harshBraking = braking
        trip.harshAcceleration = acceleration
        trip.smoothnessScore = max(40, min(100, 100 - braking * 7 - acceleration * 4))
        return trip
    }

    /// Hızın 1 m/s üzerinde olduğu süre.
    var movingDuration: TimeInterval {
        guard points.count > 1 else { return 0 }
        var total: TimeInterval = 0
        for i in 1..<points.count {
            let dt = points[i].timestamp.timeIntervalSince(points[i - 1].timestamp)
            if dt > 0, dt < 30, points[i].speedMPS > 1.0 {
                total += dt
            }
        }
        return total
    }

    var movingAverageSpeedKMH: Double {
        movingDuration > 0 ? (distanceMeters / movingDuration) * 3.6 : 0
    }

    var hasRoute: Bool { points.count >= 2 }

    var coordinates: [CLLocationCoordinate2D] { points.map(\.coordinate) }

    var totalHarshEvents: Int { harshBraking + harshAcceleration }

    /// "Kadıköy → Beşiktaş" veya "23 Ara, 14:30 Yolculuğu"
    var displayTitle: String {
        if let start = startPlaceName?.trimmingCharacters(in: .whitespaces), !start.isEmpty,
           let end = endPlaceName?.trimmingCharacters(in: .whitespaces), !end.isEmpty {
            return start == end ? "\(start) çevresi" : "\(start) → \(end)"
        }
        if let end = endPlaceName?.trimmingCharacters(in: .whitespaces), !end.isEmpty {
            return "\(end) çevresi"
        }
        return "\(Formatters.shortDate(startedAt)) Yolculuğu"
    }

    var timeRangeText: String {
        "\(Formatters.time(startedAt)) – \(Formatters.time(endedAt ?? points.last?.timestamp ?? startedAt))"
    }

    var scoreLabel: String {
        switch smoothnessScore {
        case 90...: return "Çok akıcı"
        case 75..<90: return "Akıcı"
        case 60..<75: return "Dalgalı"
        default: return "Sert sürüş"
        }
    }

    /// Hız aralığına göre sınıf: 0 = yavaş (<30), 1 = orta (30-80), 2 = hızlı (>80 km/sa)
    static func speedClass(for kmh: Double) -> Int {
        if kmh < 30 { return 0 }
        if kmh <= 80 { return 1 }
        return 2
    }
}

// MARK: - Haritada hız renkli parça

struct SpeedRun: Identifiable {
    let id: Int
    let classIndex: Int
    let coordinates: [CLLocationCoordinate2D]
}

extension Trip {
    /// Ardışık noktaları hız sınıfına göre gruplayıp harita için parçalar üretir.
    func speedRuns(maxRuns: Int = 300) -> [SpeedRun] {
        guard points.count >= 2 else { return [] }
        var runs: [SpeedRun] = []
        var currentClass: Int?
        var currentCoords: [CLLocationCoordinate2D] = []

        func flush() {
            guard !currentCoords.isEmpty, let cls = currentClass else { return }
            runs.append(SpeedRun(id: runs.count, classIndex: cls, coordinates: currentCoords))
        }

        for i in 0..<(points.count - 1) {
            let a = points[i]
            let b = points[i + 1]
            let cls = Trip.speedClass(for: (a.speedKMH + b.speedKMH) / 2)
            if cls == currentClass {
                currentCoords.append(b.coordinate)
            } else {
                flush()
                if runs.count >= maxRuns { break }
                currentClass = cls
                currentCoords = [a.coordinate, b.coordinate]
            }
        }
        flush()
        return runs
    }
}
