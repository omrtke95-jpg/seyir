import Foundation

enum Formatters {
    static let locale = Locale(identifier: "tr_TR")

    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = locale
        c.timeZone = .current
        c.firstWeekday = 2
        return c
    }()

    // MARK: Sayılar

    static func number(_ value: Double, digits: Int = 1) -> String {
        let f = NumberFormatter()
        f.locale = locale
        f.numberStyle = .decimal
        f.minimumFractionDigits = digits
        f.maximumFractionDigits = digits
        return f.string(from: NSNumber(value: value)) ?? String(format: "%.\(digits)f", value)
    }

    static func km(_ meters: Double, digits: Int = 1) -> String {
        "\(number(meters / 1000, digits: digits)) km"
    }

    static func kmValue(_ km: Double, digits: Int = 1) -> String {
        number(km, digits: digits)
    }

    static func speed(_ kmh: Double) -> String {
        "\(number(kmh, digits: 0)) km/sa"
    }

    static func score(_ value: Int) -> String { "\(value)" }

    /// "₺123,45" biçiminde Türk lirası tutarı.
    static func currency(_ value: Double) -> String {
        let f = NumberFormatter()
        f.locale = locale
        f.numberStyle = .currency
        f.currencyCode = "TRY"
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f.string(from: NSNumber(value: value)) ?? String(format: "₺%.2f", value)
    }

    // MARK: Süre

    /// "1 sa 12 dk", "23 dk", "45 sn"
    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return "\(h) sa \(m) dk" }
        if m > 0 { return "\(m) dk \(s) sn" }
        return "\(s) sn"
    }

    /// "1 sa 12 dk" (saniyesiz, özetler için)
    static func shortDuration(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        let h = total / 3600
        let m = (total % 3600) / 60
        if h > 0 { return "\(h) sa \(m) dk" }
        if m > 0 { return "\(m) dk" }
        return "\(total) sn"
    }

    /// "01:12:05" veya "12:05"
    static func clock(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%02d:%02d", m, s)
    }

    // MARK: Tarih

    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = locale
        f.calendar = calendar
        f.timeZone = .current
        f.dateFormat = format
        return f
    }

    static func dateTime(_ date: Date) -> String { formatter("d MMMM yyyy, HH:mm").string(from: date) }
    static func date(_ date: Date) -> String { formatter("d MMMM yyyy").string(from: date) }
    static func shortDate(_ date: Date) -> String { formatter("d MMM").string(from: date) }
    static func dayMonth(_ date: Date) -> String { formatter("d MMM").string(from: date) }
    static func time(_ date: Date) -> String { formatter("HH:mm").string(from: date) }
    static func monthYear(_ date: Date) -> String { formatter("MMMM yyyy").string(from: date) }
    static func monthShort(_ date: Date) -> String { formatter("MMM").string(from: date) }
    static func weekdayShort(_ date: Date) -> String { formatter("EEE").string(from: date) }
    static func weekdayLong(_ date: Date) -> String { formatter("EEEE").string(from: date) }
    static func longDate(_ date: Date) -> String { formatter("d MMMM yyyy, EEEE").string(from: date) }
    static func dayNumber(_ date: Date) -> String { formatter("d").string(from: date) }
    static func year(_ date: Date) -> String { formatter("yyyy").string(from: date) }

    static func isoDay(_ date: Date) -> String { formatter("yyyy-MM-dd").string(from: date) }
    static func isoMonth(_ date: Date) -> String { formatter("yyyy-MM").string(from: date) }

    static func iso8601(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f.string(from: date)
    }

    // MARK: Koordinat

    static func coordinate(_ lat: Double, _ lon: Double) -> String {
        String(format: "%.4f, %.4f", lat, lon)
    }

    static func greeting(for date: Date = Date()) -> String {
        let hour = calendar.component(.hour, from: date)
        switch hour {
        case 6..<12: return "Günaydın"
        case 12..<17: return "İyi günler"
        case 17..<22: return "İyi akşamlar"
        default: return "İyi geceler"
        }
    }
}
