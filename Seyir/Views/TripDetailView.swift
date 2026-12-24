import SwiftUI
import UIKit

struct TripDetailView: View {
    let tripID: UUID

    @EnvironmentObject private var store: TripStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKeys.speedColoredRoute) private var speedColoredRoute = true
    @AppStorage(SettingsKeys.energyConsumptionPer100) private var energyConsumption = 17.0
    @AppStorage(SettingsKeys.energyUnitPrice) private var energyUnitPrice = 0.0

    @State private var replayIndex: Int?
    @State private var isReplaying = false
    @State private var replayTask: Task<Void, Never>?
    @State private var noteDraft = ""
    @State private var noteLoaded = false
    @State private var showDeleteConfirm = false
    @State private var sharePayload: SharePayload?

    private var trip: Trip? { store.trip(id: tripID) }

    var body: some View {
        ZStack {
            Theme.backgroundGradient.ignoresSafeArea()

            if let trip {
                content(trip)
            } else {
                notFoundView
            }
        }
        .navigationTitle("Yolculuk Özeti")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.bg, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            if let trip {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 14) {
                        Button {
                            store.toggleFavorite(id: trip.id)
                        } label: {
                            Image(systemName: trip.isFavorite ? "star.fill" : "star")
                                .foregroundStyle(trip.isFavorite ? Theme.amber : Theme.textSecondary)
                        }
                        Menu {
                            Button { shareGPX(trip) } label: { Label("GPX olarak paylaş", systemImage: "map") }
                            Button { shareCSV(trip) } label: { Label("CSV olarak paylaş", systemImage: "tablecells") }
                            Divider()
                            Button(role: .destructive) { showDeleteConfirm = true } label: {
                                Label("Yolculuğu Sil", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                }
            }
        }
        .onAppear(perform: loadNoteIfNeeded)
        .onDisappear { replayTask?.cancel() }
        .confirmationDialog("Bu yolculuk silinsin mi?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                replayTask?.cancel()
                store.delete(id: tripID)
                dismiss()
            }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Yolculuk ve rota kaydı kalıcı olarak silinecek.")
        }
        .sheet(item: $sharePayload) { payload in
            ShareSheet(items: payload.urls)
        }
    }

    // MARK: İçerik

    private func content(_ trip: Trip) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                header(trip)
                mapCard(trip)
                statsGrid(trip)
                analysisCard(trip)
                speedCard(trip)
                placesCard(trip)
                noteCard(trip)
                exportCard(trip)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var notFoundView: some View {
        VStack(spacing: 16) {
            Image(systemName: "car.circle")
                .font(.system(size: 46, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
            Text("Yolculuk bulunamadı")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
            Text("Bu yolculuk silinmiş olabilir.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
            Button("Kapat") { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
                .frame(maxWidth: 200)
                .padding(.top, 6)
        }
        .padding(24)
    }

    private func header(_ trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                StatusPill(text: trip.source.label, color: sourceTint(trip.source), symbol: trip.source.symbol)
                if trip.isSample {
                    StatusPill(text: "Örnek veri", color: Theme.purple, symbol: "sparkles")
                }
                if trip.isFavorite {
                    StatusPill(text: "Favori", color: Theme.amber, symbol: "star.fill")
                }
                Spacer(minLength: 0)
            }
            Text(trip.displayTitle)
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(Formatters.longDate(trip.startedAt)) • \(trip.timeRangeText)")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sourceTint(_ source: TripSource) -> Color {
        switch source {
        case .automatic: return Theme.accent
        case .manual: return Theme.blue
        case .demo: return Theme.purple
        }
    }

    // MARK: Harita + oynatma

    private func mapCard(_ trip: Trip) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                TripMapView(
                    trip: trip,
                    replayIndex: replayIndex,
                    showsSpeedColors: speedColoredRoute
                )
                .frame(height: 300)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                if speedColoredRoute {
                    speedLegend
                        .padding(10)
                }
            }

            if trip.points.count >= 2 {
                replayControls(trip)
                    .padding(.top, 12)
            }
        }
        .card(padding: 10)
    }

    private var speedLegend: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(0..<3, id: \.self) { index in
                HStack(spacing: 6) {
                    Circle()
                        .fill(Theme.speedClassColor(index))
                        .frame(width: 7, height: 7)
                    Text(Theme.speedClassLabel(index))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                }
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.bg.opacity(0.82))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
    }

    private func replayControls(_ trip: Trip) -> some View {
        HStack(spacing: 12) {
            Button {
                toggleReplay(trip)
            } label: {
                Image(systemName: isReplaying ? "stop.fill" : "play.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color(red: 0.03, green: 0.10, blue: 0.08))
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Theme.accent))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: replayProgress(trip))
                    .tint(Theme.accent)
                HStack(spacing: 6) {
                    Text(replayStatusText(trip))
                    Spacer(minLength: 4)
                    if let index = replayIndex, trip.points.indices.contains(index) {
                        Text("\(Formatters.speed(trip.points[index].speedKMH)) • \(Formatters.clock(replayElapsed(trip, index))) / \(Formatters.clock(trip.duration))")
                    } else {
                        Text("Rota animasyonu")
                    }
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            }
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 4)
    }

    private func replayProgress(_ trip: Trip) -> Double {
        guard let index = replayIndex, trip.points.count > 1 else { return 0 }
        return min(1, max(0, Double(index) / Double(trip.points.count - 1)))
    }

    private func replayStatusText(_ trip: Trip) -> String {
        if isReplaying { return "Oynatılıyor…" }
        if replayIndex == nil { return "Yolculuğu oynat" }
        return "Duraklatıldı"
    }

    private func replayElapsed(_ trip: Trip, _ index: Int) -> TimeInterval {
        max(0, trip.points[index].timestamp.timeIntervalSince(trip.startedAt))
    }

    private func toggleReplay(_ trip: Trip) {
        if isReplaying {
            replayTask?.cancel()
            isReplaying = false
            return
        }
        guard trip.points.count >= 2 else { return }

        let total = trip.points.count
        let startIndex: Int
        if let current = replayIndex, current < total - 1 {
            startIndex = current
        } else {
            startIndex = 0
        }

        isReplaying = true
        replayTask?.cancel()
        replayTask = Task { @MainActor in
            let step = max(1, total / 150)
            var index = startIndex
            while !Task.isCancelled {
                replayIndex = index
                if index >= total - 1 { break }
                try? await Task.sleep(nanoseconds: 70_000_000)
                if Task.isCancelled { return }
                index = min(total - 1, index + step)
            }
            if !Task.isCancelled {
                replayIndex = total - 1
                isReplaying = false
            }
        }
    }

    // MARK: İstatistik kutuları

    private func statsGrid(_ trip: Trip) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            MetricTile(icon: "map.fill", title: "Mesafe", value: Formatters.km(trip.distanceMeters), tint: Theme.accent)
            MetricTile(icon: "clock.fill", title: "Süre", value: Formatters.shortDuration(trip.duration), tint: Theme.blue, detail: trip.timeRangeText)
            MetricTile(icon: "speedometer", title: "Ortalama Hız", value: Formatters.speed(trip.averageSpeedKMH), tint: Theme.amber)
            MetricTile(icon: "bolt.fill", title: "Maksimum Hız", value: Formatters.speed(trip.maxSpeedKMH), tint: Theme.red)
            MetricTile(
                icon: "arrow.up.right.circle.fill",
                title: "Hareketli Ort.",
                value: Formatters.speed(trip.movingAverageSpeedKMH),
                tint: Theme.purple,
                detail: "Hareket: \(Formatters.shortDuration(trip.movingDuration))"
            )
            MetricTile(icon: "leaf.fill", title: "Pürüzsüzlük", value: "\(trip.smoothnessScore) / 100", tint: Theme.accent, detail: trip.scoreLabel)
            let energyKWh = (trip.distanceMeters / 1000.0) * energyConsumption / 100.0
            MetricTile(
                icon: "bolt.fill",
                title: "Tahmini Ücret",
                value: energyUnitPrice > 0 ? Formatters.currency(energyKWh * energyUnitPrice) : "—",
                tint: Theme.accent,
                detail: energyUnitPrice > 0
                    ? "\(Formatters.number(energyKWh, digits: 2)) kWh · \(Formatters.number(energyConsumption, digits: 0)) kWh/100 km"
                    : "Birim fiyatı Ayarlar'dan girin"
            )
        }
    }

    private func analysisCard(_ trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Sürüş Analizi", subtitle: "İvmelenme ve fren davranışına göre tahmini değerlendirme")

            HStack(spacing: 18) {
                ScoreRing(score: trip.smoothnessScore, size: 86, lineWidth: 8)

                VStack(alignment: .leading, spacing: 12) {
                    analysisRow(icon: "arrow.down.right.circle.fill", title: "Sert fren", value: "\(trip.harshBraking)", tint: Theme.red)
                    analysisRow(icon: "arrow.up.right.circle.fill", title: "Sert ivmelenme", value: "\(trip.harshAcceleration)", tint: Theme.amber)
                    Text("Genel olarak \(trip.scoreLabel.lowercased()) bir sürüş.")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            Text("Puan; ani hızlanma ve yavaşlamalara göre yaklaşık hesaplanır, sürüş güvenliği ölçümü değildir.")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private func analysisRow(icon: String, title: String, value: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(tint)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: 6)
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
            Text("kez")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
        }
    }

    // MARK: Hız profili

    private func speedCard(_ trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Hız Profili", subtitle: "Zamana göre hız (km/sa)")
            SpeedChartView(trip: trip)
        }
        .card()
    }

    // MARK: Güzergâh

    private func placesCard(_ trip: Trip) -> some View {
        let first = trip.points.first
        let last = trip.points.last
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Güzergâh", subtitle: "Başlangıç ve bitiş noktaları")

            placeRow(
                color: Theme.accent,
                symbol: "flag.fill",
                title: "Başlangıç",
                name: trip.startPlaceName ?? "Konum",
                coordinate: first.map { Formatters.coordinate($0.latitude, $0.longitude) } ?? "—",
                time: Formatters.time(trip.startedAt)
            )

            Rectangle()
                .fill(Theme.stroke)
                .frame(height: 1)
                .padding(.leading, 44)

            placeRow(
                color: Theme.amber,
                symbol: "flag.checkered",
                title: "Bitiş",
                name: trip.endPlaceName ?? "Konum",
                coordinate: last.map { Formatters.coordinate($0.latitude, $0.longitude) } ?? "—",
                time: Formatters.time(trip.endedAt ?? last?.timestamp ?? trip.startedAt)
            )
        }
        .card()
    }

    private func placeRow(color: Color, symbol: String, title: String, name: String, coordinate: String, time: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.16))
                    .frame(width: 34, height: 34)
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(color)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textTertiary)
                    .tracking(0.8)
                Text(name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(coordinate)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 6)
            Text(time)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
        }
    }

    // MARK: Not

    private func noteCard(_ trip: Trip) -> some View {
        let savedNote = trip.note ?? ""
        let isDirty = noteDraft != savedNote

        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Notunuz", subtitle: "Bu yolculukla ilgili kısa bir not ekleyin")

            TextField("Örn. Sahil yolundan sakin bir akşam sürüşü…", text: $noteDraft, axis: .vertical)
                .lineLimit(2...5)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Theme.bgElevated)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Theme.stroke, lineWidth: 1)
                )

            HStack {
                if isDirty {
                    Text("Kaydedilmedi")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.amber)
                } else {
                    Text(savedNote.isEmpty ? "Henüz not yok" : "Kayıtlı")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                }
                Spacer()
                Button("Notu Kaydet") {
                    let trimmed = noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    store.update(id: trip.id) { $0.note = trimmed.isEmpty ? nil : trimmed }
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(isDirty ? Theme.accent : Theme.textTertiary)
                .disabled(!isDirty)
            }
        }
        .card()
    }

    private func loadNoteIfNeeded() {
        guard !noteLoaded else { return }
        noteDraft = trip?.note ?? ""
        noteLoaded = true
    }

    // MARK: Dışa aktarım

    private func exportCard(_ trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Dışa Aktar", subtitle: "Rotayı başka uygulamalarda kullanın")

            HStack(spacing: 10) {
                Button {
                    shareGPX(trip)
                } label: {
                    Label("GPX", systemImage: "map.fill")
                }
                .buttonStyle(SoftButtonStyle(tint: Theme.accent))

                Button {
                    shareCSV(trip)
                } label: {
                    Label("CSV", systemImage: "tablecells.fill")
                }
                .buttonStyle(SoftButtonStyle(tint: Theme.blue))
            }

            Text("GPX; harita ve navigasyon uygulamalarıyla, CSV; tablolarla uyumludur.")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
        }
        .card()
    }

    private func shareGPX(_ trip: Trip) {
        if let url = TripExporter.gpxURL(for: trip) {
            sharePayload = SharePayload(urls: [url])
        }
    }

    private func shareCSV(_ trip: Trip) {
        if let url = TripExporter.tripCSVURL(for: trip) {
            sharePayload = SharePayload(urls: [url])
        }
    }
}
