import Foundation

/// A publication revision is ordered by board day, then the actual ISO-8601 instant.
/// Legacy cached snapshots can be replaced by a valid revision; malformed remote revisions cannot win.
struct BoardRevision: Equatable, Comparable {
    let day: String
    let instant: Date

    init?(day: String, generatedAt: String) {
        let dayFormat = DateFormatter()
        dayFormat.locale = Locale(identifier: "en_US_POSIX")
        dayFormat.calendar = Calendar(identifier: .gregorian)
        dayFormat.timeZone = .gmt
        dayFormat.dateFormat = "yyyy-MM-dd"
        guard let date = dayFormat.date(from: day), dayFormat.string(from: date) == day else { return nil }
        let format = ISO8601DateFormatter()
        format.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let instant = format.date(from: generatedAt) ?? ISO8601DateFormatter().date(from: generatedAt) else { return nil }
        self.day = day
        self.instant = instant
    }

    static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.day == rhs.day ? lhs.instant < rhs.instant : lhs.day < rhs.day
    }

    static func accepts(day: String, generatedAt: String, over old: Self?) -> Bool {
        guard let incoming = Self(day: day, generatedAt: generatedAt) else { return false }
        return old.map { incoming >= $0 } ?? true
    }
}
