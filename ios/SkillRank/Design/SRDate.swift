import Foundation

/// Bộ định dạng ngày dùng lại. Tạo DateFormatter khá tốn, trước đây mỗi lần vẽ lại màn lại tạo mới.
/// Khoá theo kiểu định dạng, ngôn ngữ và múi giờ, nên đổi ngôn ngữ trong app vẫn ra đúng chữ.
enum SRDate {
    private static let lock = NSLock()
    private static var cache: [String: DateFormatter] = [:]

    static func formatter(format: String? = nil, template: String? = nil,
                          locale: Locale, timeZone: TimeZone? = nil) -> DateFormatter {
        let key = [format ?? "", template ?? "", locale.identifier, timeZone?.identifier ?? "current"].joined(separator: "|")
        lock.lock()
        defer { lock.unlock() }
        if let cached = cache[key] { return cached }
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = locale
        if let timeZone { f.timeZone = timeZone }
        if let format { f.dateFormat = format }
        if let template { f.setLocalizedDateFormatFromTemplate(template) }
        cache[key] = f
        return f
    }

    static let posix = Locale(identifier: "en_US_POSIX")

    /// Ngày của bảng ("2026-12-29") đọc theo giờ UTC, như bộ gom ghi.
    static func boardDay(_ text: String) -> Date? {
        formatter(format: "yyyy-MM-dd", locale: posix, timeZone: .gmt).date(from: text)
    }

    /// "Dec 29" hoặc "29 thg 12", theo ngôn ngữ đang chọn trong app.
    static func shortDay(_ date: Date) -> String {
        formatter(template: "MMMd", locale: L10n.locale, timeZone: .gmt).string(from: date)
    }
}
