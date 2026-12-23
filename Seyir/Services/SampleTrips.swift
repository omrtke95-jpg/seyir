import Foundation
import CoreLocation

/// CarPlay olmadan uygulamayı denemek için gerçekçi görünümlü örnek yolculuklar.
enum SampleTrips {

    private struct Template {
        let start: String
        let end: String
        let lat: Double
        let lon: Double
        let distanceKM: Double
        let averageKMH: Double
        let bearing: Double
    }

    private static let templates: [Template] = [
        Template(start: "Kadıköy", end: "Ataşehir", lat: 40.9903, lon: 29.0303, distanceKM: 9.6, averageKMH: 28, bearing: 65),
        Template(start: "Beşiktaş", end: "Sarıyer", lat: 41.0422, lon: 29.0067, distanceKM: 12.8, averageKMH: 33, bearing: 10),
        Template(start: "Bakırköy", end: "Beylikdüzü", lat: 40.9819, lon: 28.8772, distanceKM: 24.5, averageKMH: 49, bearing: 280),
        Template(start: "Ataşehir", end: "Üsküdar", lat: 40.9923, lon: 29.1244, distanceKM: 14.2, averageKMH: 31, bearing: 290),
        Template(start: "Çankaya", end: "Kızılay", lat: 39.9208, lon: 32.8541, distanceKM: 5.4, averageKMH: 25, bearing: 20),
        Template(start: "Konak", end: "Bornova", lat: 38.4192, lon: 27.1287, distanceKM: 11.6, averageKMH: 30, bearing: 45),
        Template(start: "Nilüfer", end: "Osmangazi", lat: 40.1885, lon: 28.9796, distanceKM: 16.0, averageKMH: 38, bearing: 100),
        Template(start: "Muratpaşa", end: "Konyaaltı", lat: 36.8969, lon: 30.7133, distanceKM: 8.8, averageKMH: 30, bearing: 250)
    ]

    private static let hoursAgo: [Double] = [5, 28, 52, 77, 104, 131, 162, 212, 270, 338, 438, 570, 730]

    static func generate(now: Date = Date()) -> [Trip] {
        var trips: [Trip] = []
        for (index, offset) in hoursAgo.enumerated() {
            let template = templates[index % templates.count]
            let startedAt = now.addingTimeInterval(-offset * 3600 - Double((index % 4) * 7) * 60)
            let trip = makeTrip(template: template, index: index, startedAt: startedAt)
            trips.append(trip)
        }
        return trips.sorted { $0.startedAt > $1.startedAt }
    }

    static func install(into store: TripStore = .shared) {
        store.deleteSampleTrips()
        for trip in generate() {
            store.upsert(trip)
        }
    }

    // MARK: Üretim

    private static func makeTrip(template: Template, index: Int, startedAt: Date) -> Trip {
        let routeDistance = template.distanceKM * 1000
        let duration = routeDistance / (template.averageKMH / 3.6)
        let pointCount = min(150, max(24, Int(duration / 10)))
        let interval = duration / Double(pointCount)
        let bearing = template.bearing * .pi / 180
        let phase = Double(index) * 0.7
        let latRad = template.lat * .pi / 180

        var points: [TripPoint] = []
        var totalMeters = 0.0
        var maxSpeed = 0.0

        for i in 0..<pointCount {
            let progress = Double(i) / Double(pointCount - 1)
            let timestamp = startedAt.addingTimeInterval(Double(i) * interval)

            // Yol boyunca ilerleme (metre)
            let along = routeDistance * progress
            // Hafif kıvrımlı rota
            let lateral = sin(progress * .pi * 2.4 + phase) * routeDistance * 0.05
                + sin(progress * .pi * 5.1 + phase * 1.7) * routeDistance * 0.012

            let north = along * cos(bearing) - lateral * sin(bearing)
            let east = along * sin(bearing) + lateral * cos(bearing)

            let lat = template.lat + (north / 111_320.0)
            let lon = template.lon + (east / (111_320.0 * cos(latRad)))

            // Hız profili: başta yavaş kalkış, sonda yavaşlama, ortada dalgalanma
            var factor = 0.88 + 0.22 * sin(progress * .pi * 3.0 + phase) + 0.08 * sin(progress * .pi * 9.0)
            if progress < 0.07 { factor *= (progress / 0.07) * 0.75 + 0.25 }
            if progress > 0.93 { factor *= ((1 - progress) / 0.07) * 0.8 + 0.2 }
            let speedKMH = max(0, template.averageKMH * factor)

            let point = TripPoint(
                latitude: lat,
                longitude: lon,
                altitude: 20 + Double((index * 7 + i) % 90),
                timestamp: timestamp,
                speedMPS: speedKMH / 3.6,
                horizontalAccuracy: 5,
                course: (template.bearing + 180).truncatingRemainder(dividingBy: 360)
            )

            if let previous = points.last {
                let segment = point.location.distance(from: previous.location)
                if segment < 5000 {
                    totalMeters += segment
                }
            }
            maxSpeed = max(maxSpeed, point.speedMPS)
            points.append(point)
        }

        let braking = [0, 1, 2, 0, 1, 3, 1, 0, 2, 1, 0, 1, 0][index % 13]
        let acceleration = [1, 0, 1, 0, 2, 1, 0, 1, 1, 0, 1, 0, 1][index % 13]
        let score = TripRecorder.score(braking: braking, acceleration: acceleration)

        var trip = Trip(
            startedAt: startedAt,
            endedAt: startedAt.addingTimeInterval(duration),
            points: points,
            distanceMeters: totalMeters,
            maxSpeedMPS: maxSpeed,
            source: .demo,
            startPlaceName: template.start,
            endPlaceName: template.end,
            note: nil,
            isFavorite: index == 1 || index == 6,
            harshBraking: braking,
            harshAcceleration: acceleration,
            smoothnessScore: score,
            isSample: true
        )
        if index == 1 {
            trip.note = "Sahil yolundan sakin bir akşam sürüşü."
        } else if index == 8 {
            trip.note = "Hafta sonu şehir dışı kaçamağı."
        }
        return trip
    }
}
