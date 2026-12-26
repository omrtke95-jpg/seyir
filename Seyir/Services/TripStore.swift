import Foundation
import Combine

/// Yolculukların JSON dosyasında saklandığı kalıcı depo.
final class TripStore: ObservableObject {
    static let shared = TripStore()

    @Published private(set) var trips: [Trip] = []

    private let fileURL: URL
    private let queue = DispatchQueue(label: "com.omer.seyir.tripstore", qos: .utility)

    private init() {
        AppSettings.registerDefaults()
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let folder = base.appendingPathComponent("Seyir", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        fileURL = folder.appendingPathComponent("trips.json")
        load()
    }

    // MARK: Sorgular

    func trip(id: UUID) -> Trip? {
        trips.first { $0.id == id }
    }

    var completedTrips: [Trip] {
        trips.filter { $0.endedAt != nil }.sorted { $0.startedAt > $1.startedAt }
    }

    var latestTrip: Trip? {
        completedTrips.first
    }

    var sampleCount: Int {
        trips.filter { $0.isSample }.count
    }

    // MARK: Değişiklikler

    func upsert(_ trip: Trip) {
        if let index = trips.firstIndex(where: { $0.id == trip.id }) {
            trips[index] = trip
        } else {
            trips.append(trip)
        }
        sortAndSave()
    }

    func update(id: UUID, _ mutate: (inout Trip) -> Void) {
        guard let index = trips.firstIndex(where: { $0.id == id }) else { return }
        var copy = trips[index]
        mutate(&copy)
        trips[index] = copy
        save()
    }

    func toggleFavorite(id: UUID) {
        update(id: id) { $0.isFavorite.toggle() }
    }

    func delete(id: UUID) {
        trips.removeAll { $0.id == id }
        save()
    }

    func deleteSampleTrips() {
        trips.removeAll { $0.isSample }
        sortAndSave()
    }

    func deleteAll() {
        trips.removeAll()
        save()
    }

    // MARK: Kalıcılık

    private func sortAndSave() {
        trips.sort { $0.startedAt > $1.startedAt }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else {
            trips = []
            return
        }
        let decoder = JSONDecoder()
        if let decoded = try? decoder.decode([Trip].self, from: data) {
            let sanitized = decoded.map { $0.sanitizedForGPSOutliers() }
            trips = sanitized.sorted { $0.startedAt > $1.startedAt }
            // Eski sürümlerden kalan GPS sıçramalı kayıtları (ör. 262 km/sa) bir kez temizleyip kaydet.
            if sanitized != decoded {
                save()
            }
        } else {
            trips = []
        }
    }

    private func save() {
        let snapshot = trips
        let url = fileURL
        queue.async {
            let encoder = JSONEncoder()
            guard let data = try? encoder.encode(snapshot) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }
}
