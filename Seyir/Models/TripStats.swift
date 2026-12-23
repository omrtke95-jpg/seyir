import Foundation

enum StatsPeriod: String, CaseIterable, Identifiable {
    case week, month, year, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .week: return "Hafta"
        case .month: return "Ay"
        case .year: return "Yıl"
        case .all: return "Tümü"
        }
    }

    var rangeTitle: String {
        switch self {
        case .week: return "Son 7 gün"
        case .month: return "Son 30 gün"
        case .year: return "Son 12 ay"
        case .all: return "Tüm zamanlar"
        }
    }
}

struct DistanceBucket: Identifiable, Hashable {
    let id: String
    let label: String
    let distanceKM: Double
    let tripCount: Int
}

struct WeekdayBucket: Identifiable, Hashable {
    let id: Int
    let label: String
    let distanceKM: Double
}

struct StatsSummary: Hashable {
    let tripCount: Int
    let totalDistanceKM: Double
    let totalDuration: TimeInterval
    let averageSpeedKMH: Double
    let averageScore: Int
    let averageTripKM: Double
    let longestTrip: Trip?
    let totalHarshEvents: Int

    static let empty = StatsSummary(
        tripCount: 0, totalDistanceKM: 0, totalDuration: 0,
        averageSpeedKMH: 0, averageScore: 0, averageTripKM: 0,
        longestTrip: nil, totalHarshEvents: 0
    )
}

enum TripStatistics {

    private static var calendar: Calendar { Formatters.calendar }

    static func completed(_ trips: [Trip]) -> [Trip] {
        trips.filter { $0.endedAt != nil }
    }

    /// Seçilen döneme giren tamamlanmış yolculuklar.
    static func trips(_ trips: [Trip], in period: StatsPeriod, now: Date = Date()) -> [Trip] {
        let done = completed(trips)
        let cal = calendar
        let startOfToday = cal.startOfDay(for: now)

        switch period {
        case .all:
            return done
        case .week:
            guard let start = cal.date(byAdding: .day, value: -6, to: startOfToday) else { return done }
            return done.filter { $0.startedAt >= start }
        case .month:
            guard let start = cal.date(byAdding: .day, value: -29, to: startOfToday) else { return done }
            return done.filter { $0.startedAt >= start }
        case .year:
            guard let startOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: now)),
                  let start = cal.date(byAdding: .month, value: -11, to: startOfMonth) else { return done }
            return done.filter { $0.startedAt >= start }
        }
    }

    static func summary(for trips: [Trip]) -> StatsSummary {
        let done = completed(trips)
        guard !done.isEmpty else { return .empty }

        let distance = done.reduce(0) { $0 + $1.distanceMeters } / 1000
        let duration = done.reduce(0) { $0 + $1.duration }
        let avgSpeed = duration > 0 ? (distance / (duration / 3600)) : 0
        let avgScore = Int((Double(done.reduce(0) { $0 + $1.smoothnessScore }) / Double(done.count)).rounded())
        let longest = done.max { $0.distanceMeters < $1.distanceMeters }
        let harsh = done.reduce(0) { $0 + $1.totalHarshEvents }

        return StatsSummary(
            tripCount: done.count,
            totalDistanceKM: distance,
            totalDuration: duration,
            averageSpeedKMH: avgSpeed,
            averageScore: avgScore,
            averageTripKM: distance / Double(done.count),
            longestTrip: longest,
            totalHarshEvents: harsh
        )
    }

    /// Grafik için mesafe kovaları. Hafta: 7 gün, Ay: 30 gün, Yıl/Tümü: son 12 ay.
    static func distanceBuckets(for trips: [Trip], period: StatsPeriod, now: Date = Date()) -> [DistanceBucket] {
        let done = completed(trips)
        let cal = calendar
        let startOfToday = cal.startOfDay(for: now)

        switch period {
        case .week, .month:
            let dayCount = period == .week ? 7 : 30
            var buckets: [DistanceBucket] = []
            for offset in stride(from: dayCount - 1, through: 0, by: -1) {
                guard let day = cal.date(byAdding: .day, value: -offset, to: startOfToday),
                      let nextDay = cal.date(byAdding: .day, value: 1, to: day) else { continue }
                let dayTrips = done.filter { $0.startedAt >= day && $0.startedAt < nextDay }
                let km = dayTrips.reduce(0) { $0 + $1.distanceMeters } / 1000
                let label: String
                if period == .week {
                    label = Formatters.weekdayShort(day)
                } else {
                    label = Formatters.dayMonth(day)
                }
                let id = Formatters.isoDay(day)
                buckets.append(DistanceBucket(id: id, label: label, distanceKM: km, tripCount: dayTrips.count))
            }
            return buckets

        case .year, .all:
            var buckets: [DistanceBucket] = []
            guard let currentMonthStart = cal.date(from: cal.dateComponents([.year, .month], from: now)) else { return [] }
            for offset in stride(from: 11, through: 0, by: -1) {
                guard let monthStart = cal.date(byAdding: .month, value: -offset, to: currentMonthStart),
                      let nextMonth = cal.date(byAdding: .month, value: 1, to: monthStart) else { continue }
                let monthTrips = done.filter { $0.startedAt >= monthStart && $0.startedAt < nextMonth }
                let km = monthTrips.reduce(0) { $0 + $1.distanceMeters } / 1000
                buckets.append(
                    DistanceBucket(
                        id: Formatters.isoMonth(monthStart),
                        label: Formatters.monthShort(monthStart),
                        distanceKM: km,
                        tripCount: monthTrips.count
                    )
                )
            }
            return buckets
        }
    }

    /// Pazartesi'den başlayarak 7 günün mesafe toplamı.
    static func weekdayBuckets(for trips: [Trip]) -> [WeekdayBucket] {
        let done = completed(trips)
        let cal = calendar
        let labels = ["Pzt", "Sal", "Çar", "Per", "Cum", "Cmt", "Paz"]
        var totals = Array(repeating: 0.0, count: 7)
        for trip in done {
            // Calendar weekday: 1 = Pazar ... 7 = Cumartesi → Pazartesi = 0
            let weekday = cal.component(.weekday, from: trip.startedAt)
            let index = (weekday + 5) % 7
            totals[index] += trip.distanceMeters / 1000
        }
        return (0..<7).map { WeekdayBucket(id: $0, label: labels[$0], distanceKM: totals[$0]) }
    }

    /// Belirtilen dönemde haftanın en yoğun günü (0 = Pazartesi). Veri yoksa nil.
    static func busiestWeekday(for trips: [Trip]) -> String? {
        let buckets = weekdayBuckets(for: trips)
        guard let best = buckets.max(by: { $0.distanceKM < $1.distanceKM }), best.distanceKM > 0 else { return nil }
        let names = ["Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi", "Pazar"]
        return names[best.id]
    }
}
