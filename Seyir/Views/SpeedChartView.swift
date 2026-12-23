import SwiftUI
import Charts

struct SpeedSample: Identifiable {
    let id: Int
    let elapsed: TimeInterval
    let speedKMH: Double
}

/// Yolculuk boyunca hızın zaman içindeki değişimi.
struct SpeedChartView: View {
    let trip: Trip

    private var samples: [SpeedSample] {
        let points = trip.points
        guard !points.isEmpty else { return [] }
        let start = trip.startedAt
        let step = max(1, points.count / 160)
        var result: [SpeedSample] = []
        var index = 0
        while index < points.count {
            let point = points[index]
            result.append(
                SpeedSample(
                    id: index,
                    elapsed: max(0, point.timestamp.timeIntervalSince(start)),
                    speedKMH: point.speedKMH
                )
            )
            index += step
        }
        if let last = points.last, let lastId = result.last?.id, lastId != points.count - 1 {
            result.append(
                SpeedSample(
                    id: points.count - 1,
                    elapsed: max(0, last.timestamp.timeIntervalSince(start)),
                    speedKMH: last.speedKMH
                )
            )
        }
        return result
    }

    private var maxSpeed: Double {
        max(20, (samples.map(\.speedKMH).max() ?? 20) * 1.12)
    }

    var body: some View {
        if samples.count < 2 {
            Text("Hız profili için yeterli veri yok.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 120)
        } else {
            Chart(samples) { sample in
                AreaMark(
                    x: .value("Süre", sample.elapsed),
                    y: .value("Hız", sample.speedKMH)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Theme.accent.opacity(0.42), Theme.accent.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("Süre", sample.elapsed),
                    y: .value("Hız", sample.speedKMH)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Theme.accent)
                .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            }
            .chartYScale(domain: 0...maxSpeed)
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) { value in
                    AxisGridLine().foregroundStyle(Color.white.opacity(0.06))
                    AxisValueLabel {
                        if let seconds = value.as(Double.self) {
                            Text(Formatters.shortDuration(seconds))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(Color.white.opacity(0.06))
                    AxisValueLabel {
                        if let speed = value.as(Double.self) {
                            Text(Formatters.number(speed, digits: 0))
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                }
            }
            .frame(height: 170)
        }
    }
}
