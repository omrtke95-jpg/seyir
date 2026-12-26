import SwiftUI
import MapKit
import CoreLocation

/// Yolculuk rotasını hız renkleriyle ve başlangıç/bitiş işaretleriyle gösteren harita.
struct TripMapView: View {
    let trip: Trip
    var replayIndex: Int? = nil
    var showsSpeedColors: Bool = true
    var interactive: Bool = true

    // Rota hesapları body'nin her yenilenmesinde (ör. oynatma sırasında) tekrarlanmasın diye bir kez üretilir.
    @State private var cachedRuns: [SpeedRun]
    @State private var cachedRegion: MKCoordinateRegion

    init(trip: Trip, replayIndex: Int? = nil, showsSpeedColors: Bool = true, interactive: Bool = true) {
        self.trip = trip
        self.replayIndex = replayIndex
        self.showsSpeedColors = showsSpeedColors
        self.interactive = interactive
        _cachedRuns = State(initialValue: trip.speedRuns())
        _cachedRegion = State(initialValue: Self.makeRegion(for: trip))
    }

    private var runs: [SpeedRun] { cachedRuns }

    private static func makeRegion(for trip: Trip) -> MKCoordinateRegion {
        let coords = trip.coordinates
        guard let first = coords.first else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 39.0, longitude: 35.0),
                span: MKCoordinateSpan(latitudeDelta: 5, longitudeDelta: 5)
            )
        }
        var minLat = first.latitude, maxLat = first.latitude
        var minLon = first.longitude, maxLon = first.longitude
        for c in coords {
            minLat = min(minLat, c.latitude)
            maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude)
            maxLon = max(maxLon, c.longitude)
        }
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2)
        let latDelta = max((maxLat - minLat) * 1.45, 0.006)
        let lonDelta = max((maxLon - minLon) * 1.45, 0.006)
        return MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta))
    }

    var body: some View {
        Group {
            if trip.hasRoute {
                Map(initialPosition: .region(cachedRegion), interactionModes: interactive ? .all : []) {
                    if showsSpeedColors {
                        ForEach(runs) { run in
                            MapPolyline(coordinates: run.coordinates)
                                .stroke(
                                    Theme.speedClassColor(run.classIndex),
                                    style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
                                )
                        }
                    } else {
                        MapPolyline(coordinates: trip.coordinates)
                            .stroke(Theme.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                    }

                    if let first = trip.points.first {
                        Annotation("Başlangıç", coordinate: first.coordinate) {
                            marker(symbol: "flag.fill", color: Theme.accent)
                        }
                        .annotationTitles(.hidden)
                    }

                    if let last = trip.points.last {
                        Annotation("Bitiş", coordinate: last.coordinate) {
                            marker(symbol: "flag.checkered", color: Theme.amber)
                        }
                        .annotationTitles(.hidden)
                    }

                    if let index = replayIndex, trip.points.indices.contains(index) {
                        Annotation("Araç", coordinate: trip.points[index].coordinate) {
                            replayMarker
                        }
                        .annotationTitles(.hidden)
                    }
                }
                .mapStyle(.standard(pointsOfInterest: .excludingAll))
                .onChange(of: trip.id) { _, _ in refreshCache() }
                .onChange(of: trip.points.count) { _, _ in refreshCache() }
            } else {
                ZStack {
                    Theme.bgElevated
                    VStack(spacing: 8) {
                        Image(systemName: "map")
                            .font(.system(size: 26, weight: .semibold))
                            .foregroundStyle(Theme.textTertiary)
                        Text("Rota verisi yok")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
    }

    private func refreshCache() {
        cachedRuns = trip.speedRuns()
        cachedRegion = Self.makeRegion(for: trip)
    }

    private func marker(symbol: String, color: Color) -> some View {
        ZStack {
            Circle()
                .fill(color)
                .frame(width: 26, height: 26)
                .shadow(color: Color.black.opacity(0.35), radius: 4, y: 2)
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .heavy))
                .foregroundStyle(Color.black.opacity(0.85))
        }
    }

    private var replayMarker: some View {
        ZStack {
            Circle()
                .fill(Color.white)
                .frame(width: 30, height: 30)
                .shadow(color: Color.black.opacity(0.4), radius: 5, y: 2)
            Circle()
                .fill(Theme.blue)
                .frame(width: 24, height: 24)
            Image(systemName: "car.fill")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Color.white)
        }
    }
}
