import SwiftUI

struct TripListView: View {
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var appModel: AppModel

    enum Filter: String, CaseIterable, Identifiable {
        case all, favorites
        var id: String { rawValue }
        var title: String { self == .all ? "Tümü" : "Favoriler" }
    }

    @State private var searchText = ""
    @State private var filter: Filter = .all
    @State private var deleteCandidate: Trip?

    private var filteredTrips: [Trip] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.completedTrips.filter { trip in
            if filter == .favorites, !trip.isFavorite { return false }
            guard !query.isEmpty else { return true }
            let haystack = [
                trip.displayTitle,
                trip.startPlaceName ?? "",
                trip.endPlaceName ?? "",
                trip.note ?? "",
                trip.source.label
            ].joined(separator: " ").lowercased()
            return haystack.contains(query)
        }
    }

    private var groups: [TripGroup] {
        var order: [String] = []
        var buckets: [String: [Trip]] = [:]
        for trip in filteredTrips {
            let key = Formatters.isoMonth(trip.startedAt)
            if buckets[key] == nil {
                order.append(key)
                buckets[key] = []
            }
            buckets[key]?.append(trip)
        }
        return order.compactMap { key in
            guard let trips = buckets[key], let first = trips.first else { return nil }
            return TripGroup(id: key, title: Formatters.monthYear(first.startedAt), trips: trips)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 14) {
                        header
                        SearchField(placeholder: "Yolculuk, yer veya not ara", text: $searchText)
                        filterPicker

                        if store.completedTrips.isEmpty {
                            emptyState
                        } else if filteredTrips.isEmpty {
                            noResultsState
                        } else {
                            ForEach(groups) { group in
                                monthSection(group)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 30)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog(
                "Yolculuk silinsin mi?",
                isPresented: Binding(
                    get: { deleteCandidate != nil },
                    set: { newValue in if !newValue { deleteCandidate = nil } }
                ),
                titleVisibility: .visible,
                presenting: deleteCandidate
            ) { trip in
                Button("Sil", role: .destructive) {
                    store.delete(id: trip.id)
                    deleteCandidate = nil
                }
                Button("Vazgeç", role: .cancel) { deleteCandidate = nil }
            } message: { trip in
                Text("\(trip.displayTitle) ve rota kaydı kalıcı olarak silinecek.")
            }
        }
    }

    // MARK: Başlık

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("GEÇMİŞ")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .tracking(2.4)
                    .foregroundStyle(Theme.accent)
                Text("Yolculukların")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer()
            if !store.completedTrips.isEmpty {
                StatusPill(
                    text: "\(filteredTrips.count) yolculuk",
                    color: Theme.accent,
                    symbol: "list.bullet"
                )
            }
        }
        .padding(.top, 4)
    }

    private var filterPicker: some View {
        HStack(spacing: 8) {
            ForEach(Filter.allCases) { option in
                let selected = option == filter
                Button {
                    filter = option
                } label: {
                    HStack(spacing: 5) {
                        if option == .favorites {
                            Image(systemName: "star.fill").font(.system(size: 10, weight: .bold))
                        }
                        Text(option.title)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(selected ? Color(red: 0.03, green: 0.10, blue: 0.08) : Theme.textSecondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        Capsule().fill(selected ? Theme.accent : Color.white.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }

    // MARK: Ay bölümleri

    private func monthSection(_ group: TripGroup) -> some View {
        let totalKm = group.trips.reduce(0) { $0 + $1.distanceKM }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(group.title.capitalized)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("\(group.trips.count) yolculuk • \(Formatters.kmValue(totalKm)) km")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(group.trips.enumerated()), id: \.element.id) { index, trip in
                    TripRow(
                        trip: trip,
                        onTap: { appModel.presentedTrip = TripPresentation(id: trip.id) },
                        onFavorite: { store.toggleFavorite(id: trip.id) },
                        onDelete: { deleteCandidate = trip }
                    )
                    if index < group.trips.count - 1 {
                        Rectangle()
                            .fill(Theme.stroke)
                            .frame(height: 1)
                            .padding(.leading, 68)
                    }
                }
            }
            .card(padding: 0, cornerRadius: 22)
        }
    }

    // MARK: Boş durumlar

    private var emptyState: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().fill(Theme.accent.opacity(0.12)).frame(width: 74, height: 74)
                Image(systemName: "car.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Theme.accent)
            }
            Text("Henüz yolculuk yok")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
            Text("İlk yolculuğunu Seyir sekmesindeki \"Yolculuğu Başlat\" düğmesiyle kaydedebilirsin. Uygulamayı denemek için örnek veri yükleyebilirsin.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                SampleTrips.install()
            } label: {
                Label("Örnek Verileri Yükle", systemImage: "sparkles")
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 4)
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .card()
    }

    private var noResultsState: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
            Text("Sonuç bulunamadı")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
            Text(filter == .favorites && searchText.isEmpty ? "Henüz favori yolculuğun yok. Bir yolculuğun yanındaki yıldıza dokunarak ekleyebilirsin." : "Arama ve filtreye uyan bir yolculuk yok.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .card()
    }
}

struct TripGroup: Identifiable {
    let id: String
    let title: String
    let trips: [Trip]
}

struct TripRow: View {
    let trip: Trip
    let onTap: () -> Void
    let onFavorite: () -> Void
    let onDelete: () -> Void

    @AppStorage(SettingsKeys.energyConsumptionPer100) private var energyConsumption = 17.0
    @AppStorage(SettingsKeys.energyUnitPrice) private var energyUnitPrice = 0.0

    private var tint: Color {
        switch trip.source {
        case .automatic: return Theme.accent
        case .manual: return Theme.blue
        case .demo: return Theme.purple
        }
    }

    private var costText: String? {
        guard energyUnitPrice > 0 else { return nil }
        let cost = (trip.distanceMeters / 1000.0) * energyConsumption / 100.0 * energyUnitPrice
        return Formatters.currency(cost)
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(tint.opacity(0.15))
                    .frame(width: 42, height: 42)
                Image(systemName: trip.source.symbol)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(trip.displayTitle)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    if trip.isSample {
                        Text("Örnek")
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .foregroundStyle(Theme.purple)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Theme.purple.opacity(0.16)))
                    }
                }

                Text("\(Formatters.shortDate(trip.startedAt)) • \(Formatters.time(trip.startedAt)) • \(Formatters.shortDuration(trip.duration))")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)

                HStack(spacing: 10) {
                    Label(Formatters.km(trip.distanceMeters), systemImage: "map.fill")
                    Label(Formatters.speed(trip.averageSpeedKMH), systemImage: "speedometer")
                    Label("\(trip.smoothnessScore) puan", systemImage: "leaf.fill")
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 6) {
                if let costText {
                    Text(costText)
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.accent)
                        .monospacedDigit()
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.accent.opacity(0.12)))
                        .fixedSize()
                }
                Button(action: onFavorite) {
                    Image(systemName: trip.isFavorite ? "star.fill" : "star")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(trip.isFavorite ? Theme.amber : Theme.textTertiary)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .contextMenu {
            Button(action: onFavorite) {
                Label(trip.isFavorite ? "Favoriden Çıkar" : "Favorilere Ekle", systemImage: trip.isFavorite ? "star.slash" : "star")
            }
            Button(role: .destructive, action: onDelete) {
                Label("Sil", systemImage: "trash")
            }
        }
    }
}
