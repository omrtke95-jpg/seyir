import Foundation

/// Yolculukları GPX / CSV / JSON olarak dışa aktarır.
enum TripExporter {

    // MARK: Dosya adresleri

    static func gpxURL(for trip: Trip) -> URL? {
        write(gpxString(for: trip), name: "Seyir-\(stamp(trip.startedAt)).gpx")
    }

    static func tripCSVURL(for trip: Trip) -> URL? {
        write(trackCSVString(for: trip), name: "Seyir-\(stamp(trip.startedAt))-rota.csv")
    }

    static func summaryCSVURL(trips: [Trip]) -> URL? {
        write(summaryCSVString(trips: trips), name: "Seyir-tum-yolculuklar.csv")
    }

    static func backupJSONURL(trips: [Trip]) -> URL? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(trips) else { return nil }
        return writeData(data, name: "Seyir-yedek.json")
    }

    // MARK: GPX

    static func gpxString(for trip: Trip) -> String {
        var lines: [String] = []
        lines.append("<?xml version=\"1.0\" encoding=\"UTF-8\"?>")
        lines.append("<gpx version=\"1.1\" creator=\"Seyir\" xmlns=\"http://www.topografix.com/GPX/1/1\">")
        lines.append("  <metadata><name>\(xmlEscape(trip.displayTitle))</name><time>\(Formatters.iso8601(trip.startedAt))</time></metadata>")
        lines.append("  <trk>")
        lines.append("    <name>\(xmlEscape(trip.displayTitle))</name>")
        lines.append("    <type>driving</type>")
        lines.append("    <trkseg>")
        for point in trip.points {
            lines.append("      <trkpt lat=\"\(String(format: "%.6f", point.latitude))\" lon=\"\(String(format: "%.6f", point.longitude))\">")
            lines.append("        <ele>\(String(format: "%.1f", point.altitude))</ele>")
            lines.append("        <time>\(Formatters.iso8601(point.timestamp))</time>")
            lines.append("      </trkpt>")
        }
        lines.append("    </trkseg>")
        lines.append("  </trk>")
        lines.append("</gpx>")
        return lines.joined(separator: "\n")
    }

    // MARK: CSV

    static func summaryCSVString(trips: [Trip]) -> String {
        var rows: [String] = []
        rows.append("id;baslangic;bitis;kaynak;baslangic_yeri;bitis_yeri;mesafe_km;sure_dk;ortalama_hiz_km_sa;maksimum_hiz_km_sa;puan;sert_fren;sert_ivmelenme;favori;not")
        let sorted = trips.sorted { $0.startedAt > $1.startedAt }
        for trip in sorted {
            let columns: [String] = [
                trip.id.uuidString,
                Formatters.iso8601(trip.startedAt),
                Formatters.iso8601(trip.endedAt ?? trip.startedAt),
                trip.source.label,
                trip.startPlaceName ?? "",
                trip.endPlaceName ?? "",
                String(format: "%.3f", trip.distanceKM).replacingOccurrences(of: ".", with: ","),
                String(format: "%.2f", trip.duration / 60).replacingOccurrences(of: ".", with: ","),
                String(format: "%.1f", trip.averageSpeedKMH).replacingOccurrences(of: ".", with: ","),
                String(format: "%.1f", trip.maxSpeedKMH).replacingOccurrences(of: ".", with: ","),
                "\(trip.smoothnessScore)",
                "\(trip.harshBraking)",
                "\(trip.harshAcceleration)",
                trip.isFavorite ? "evet" : "hayir",
                trip.note ?? ""
            ]
            rows.append(columns.map(csvField).joined(separator: ";"))
        }
        return rows.joined(separator: "\n")
    }

    static func trackCSVString(for trip: Trip) -> String {
        var rows: [String] = []
        rows.append("zaman;enlem;boylam;irtifa_m;hiz_km_sa;dogruluk_m")
        for point in trip.points {
            rows.append([
                Formatters.iso8601(point.timestamp),
                trNumber(point.latitude, digits: 6),
                trNumber(point.longitude, digits: 6),
                trNumber(point.altitude, digits: 1),
                trNumber(point.speedKMH, digits: 1),
                trNumber(point.horizontalAccuracy, digits: 1)
            ].joined(separator: ";"))
        }
        return rows.joined(separator: "\n")
    }

    // MARK: Yardımcılar

    /// Türkçe Excel uyumu için ondalık virgülü kullanır (özet CSV ile aynı biçim).
    private static func trNumber(_ value: Double, digits: Int) -> String {
        String(format: "%.\(digits)f", value).replacingOccurrences(of: ".", with: ",")
    }

    private static func csvField(_ value: String) -> String {
        var cleaned = value.replacingOccurrences(of: "\"", with: "\"\"")
        // Formül enjeksiyonu koruması: =, +, -, @ ile başlayan (boşluklardan sonra da) metni etkisizleştir.
        let probe = cleaned.drop(while: { $0 == " " || $0 == "\t" })
        if let first = probe.first, "=+-@".contains(first) {
            cleaned = "'" + cleaned
        }
        if cleaned.contains(";") || cleaned.contains("\"") || cleaned.contains("\n") {
            return "\"\(cleaned)\""
        }
        return cleaned
    }

    private static func xmlEscape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }

    private static func stamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd-HHmm"
        return f.string(from: date)
    }

    private static func exportFolder() -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("SeyirExports", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private static func write(_ string: String, name: String) -> URL? {
        guard let data = string.data(using: .utf8) else { return nil }
        return writeData(data, name: name)
    }

    private static func writeData(_ data: Data, name: String) -> URL? {
        let url = exportFolder().appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
