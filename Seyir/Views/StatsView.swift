import SwiftUI
import Charts

struct StatsView: View {
    @EnvironmentObject private var store: TripStore
    @EnvironmentObject private var config: RemoteConfigService
    @EnvironmentObject private var appModel: AppModel

    @State private var period: StatsPeriod = .week
    @AppStorage(SettingsKeys.energyConsumptionPer100) private var energyConsumption = 17.0
    @AppStorage(SettingsKeys.energyUnitPrice) private var energyUnitPrice = 0.0

    private var periodTrips: [Trip] {
        TripStatistics.trips(store.trips, in: period)
    }

    private var summary: StatsSummary {
        TripStatistics.summary(for: periodTrips)
    }

    private var buckets: [DistanceBucket] {
        TripStatistics.distanceBuckets(for: store.trips, period: period)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        header
                        periodPicker

                        if periodTrips.isEmpty {
                            emptyCard
                        } else {
                            overviewCard
                            distanceCard
                            if period != .week {
                                weekdayCard
                            }
                            insightsCard
                            topTripsCard
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 30)
                }
                .scrollIndicators(.hidden)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    // MARK: Başlık

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("İSTATİSTİK")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .tracking(2.4)
                    .foregroundStyle(Theme.accent)
                Text("Sürüş özetin")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer()
            StatusPill(text: period.rangeTitle, color: Theme.blue, symbol: "calendar")
        }
        .padding(.top, 4)
    }

    private var periodPicker: some View {
        HStack(spacing: 4) {
            ForEach(StatsPeriod.allCases) { option in
                let selected = option == period
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        period = option
                    }
                } label: {
                    Text(option.title)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(selected ? Color(red: 0.03, green: 0.10, blue: 0.08) : Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(selected ? Theme.accent : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
    }

    // MARK: Genel bakış

    private var overviewCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("TOPLAM MESAFE • \(period.rangeTitle.uppercased())")
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .tracking(1.3)
                .foregroundStyle(Theme.accent)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Formatters.kmValue(summary.totalDistanceKM))
                    .font(.system(size: 46, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("km")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                MetricTile(icon: "car.fill", title: "Yolculuk", value: "\(summary.tripCount)", tint: Theme.accent, detail: "Ort. \(Formatters.km(summary.averageTripKM * 1000))")
                MetricTile(icon: "clock.fill", title: "Süre", value: Formatters.shortDuration(summary.totalDuration), tint: Theme.blue, detail: "Direksiyon başında")
                MetricTile(icon: "speedometer", title: "Ortalama Hız", value: Formatters.speed(summary.averageSpeedKMH), tint: Theme.amber)
                MetricTile(icon: "leaf.fill", title: "Ortalama Puan", value: "\(summary.averageScore) / 100", tint: Theme.purple, detail: summary.averageScore >= 85 ? "Akıcı sürüş" : "Geliştirilebilir")
            }

            if period == .week, let goal = config.config.weeklyGoalKm {
                let progress = min(1, summary.totalDistanceKM / max(goal, 1))
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Haftalık hedef")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                        Spacer()
                        Text("%\(Formatters.number(progress * 100, digits: 0)) • \(Formatters.number(summary.totalDistanceKM, digits: 0)) / \(Formatters.number(goal, digits: 0)) km")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.accent)
                    }
                    ProgressView(value: progress)
                        .tint(Theme.accent)
                }
                .padding(.top, 2)
            }
        }
        .card(padding: 18)
    }

    // MARK: Mesafe grafiği

    private var distanceCard: some View {
        let xCount = buckets.count > 12 ? 6 : min(7, buckets.count)
        let maxKm = max(1, (buckets.map(\.distanceKM).max() ?? 0) * 1.15)
        return VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Mesafe Grafiği", subtitle: period == .week || period == .month ? "Günlük toplam (km)" : "Aylık toplam (km)")

            Chart(buckets) { bucket in
                BarMark(
                    x: .value("Tarih", bucket.label),
                    y: .value("Mesafe", bucket.distanceKM)
                )
                .foregroundStyle(Theme.accentGradient)
                .cornerRadius(4)
            }
            .chartYScale(domain: 0...maxKm)
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: xCount)) { value in
                    AxisValueLabel {
                        if let label = value.as(String.self) {
                            Text(label)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(Color.white.opacity(0.06))
                    AxisValueLabel {
                        if let km = value.as(Double.self) {
                            Text(Formatters.number(km, digits: 0))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                }
            }
            .frame(height: 190)
        }
        .card()
    }

    // MARK: Haftanın günleri

    private var weekdayCard: some View {
        let weekdayData = TripStatistics.weekdayBuckets(for: periodTrips)
        let maxID = weekdayData.max(by: { $0.distanceKM < $1.distanceKM })?.id
        let maxKm = max(1, (weekdayData.map(\.distanceKM).max() ?? 0) * 1.15)
        return VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Haftanın Günleri", subtitle: "Dönem içinde günlere göre mesafe (km)")

            Chart(weekdayData) { bucket in
                BarMark(
                    x: .value("Gün", bucket.label),
                    y: .value("Mesafe", bucket.distanceKM)
                )
                .foregroundStyle(bucket.id == maxID ? Theme.amber : Theme.blue)
                .cornerRadius(5)
            }
            .chartYScale(domain: 0...maxKm)
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let label = value.as(String.self) {
                            Text(label)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(Color.white.opacity(0.06))
                    AxisValueLabel {
                        if let km = value.as(Double.self) {
                            Text(Formatters.number(km, digits: 0))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                }
            }
            .frame(height: 170)
        }
        .card()
    }

    // MARK: Öne çıkanlar

    private var insightsCard: some View {
        let energyKWh = summary.totalDistanceKM * energyConsumption / 100.0
        let energyCost = energyKWh * energyUnitPrice
        return VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Öne Çıkanlar", subtitle: period.rangeTitle)

            if let longest = summary.longestTrip {
                Button {
                    appModel.presentedTrip = TripPresentation(id: longest.id)
                } label: {
                    HStack(spacing: 12) {
                        IconBadge(symbol: "trophy.fill", tint: Theme.amber, size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("En uzun yolculuk")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Theme.textSecondary)
                            Text(longest.displayTitle)
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        Text(Formatters.km(longest.distanceMeters))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.accent)
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            if let busiest = TripStatistics.busiestWeekday(for: periodTrips) {
                insightRow(icon: "calendar.badge.clock", title: "En yoğun gün", value: busiest, tint: Theme.blue)
            }

            insightRow(
                icon: "bolt.fill",
                title: "Tahmini enerji",
                value: "\(Formatters.number(energyKWh, digits: 1)) kWh",
                tint: Theme.purple
            )

            if energyUnitPrice > 0 {
                insightRow(
                    icon: "turkishlirasign.circle.fill",
                    title: "Tahmini maliyet",
                    value: Formatters.currency(energyCost),
                    tint: Theme.accent
                )
            }

            insightRow(
                icon: "exclamationmark.triangle.fill",
                title: "Sert manevra",
                value: "\(summary.totalHarshEvents) kez",
                tint: Theme.red
            )

            Text("Enerji tüketimi Ayarlar'daki \(Formatters.number(energyConsumption, digits: 0)) kWh/100 km değerine göre hesaplanır; bilgilendirme amaçlıdır.")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
    }

    private func insightRow(icon: String, title: String, value: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            IconBadge(symbol: icon, tint: tint, size: 36)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 6)
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    // MARK: En uzun yolculuklar

    private var topTripsCard: some View {
        let top = periodTrips.sorted { $0.distanceMeters > $1.distanceMeters }.prefix(3)
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "En Uzun Yolculuklar", subtitle: "Dönemin ilk 3 rotası")

            ForEach(Array(top.enumerated()), id: \.element.id) { index, trip in
                Button {
                    appModel.presentedTrip = TripPresentation(id: trip.id)
                } label: {
                    HStack(spacing: 12) {
                        Text("\(index + 1)")
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundStyle(index == 0 ? Theme.amber : Theme.textSecondary)
                            .frame(width: 26, height: 26)
                            .background(Circle().fill(Color.white.opacity(0.06)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(trip.displayTitle)
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text("\(Formatters.shortDate(trip.startedAt)) • \(Formatters.shortDuration(trip.duration))")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Theme.textTertiary)
                        }
                        Spacer(minLength: 6)
                        Text(Formatters.km(trip.distanceMeters))
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.accent)
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if index < top.count - 1 {
                    Rectangle().fill(Theme.stroke).frame(height: 1).padding(.leading, 38)
                }
            }
        }
        .card()
    }

    // MARK: Boş durum

    private var emptyCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().fill(Theme.blue.opacity(0.12)).frame(width: 74, height: 74)
                Image(systemName: "chart.bar.xaxis")
                    .font(.system(size: 27, weight: .bold))
                    .foregroundStyle(Theme.blue)
            }
            Text("\(period.rangeTitle) için yolculuk yok")
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
            Text(store.completedTrips.isEmpty ? "İstatistiklerin oluşması için en az bir tamamlanmış yolculuk gerekiyor. Örnek verilerle grafikleri hemen görebilirsin." : "Farklı bir dönem seçebilir veya tüm zamanlara bakabilirsin.")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if store.completedTrips.isEmpty {
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        SampleTrips.install()
                    }
                } label: {
                    Label("Örnek Verileri Yükle", systemImage: "sparkles")
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 4)
            } else if period != .all {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        period = .all
                    }
                } label: {
                    Label("Tüm Zamanları Gör", systemImage: "calendar")
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.top, 4)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .card()
    }
}
