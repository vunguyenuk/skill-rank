import Foundation
import Observation

/// Điểm nóng theo ngày, lấy từ các bảng mà máy này đã tải. Mỗi số là điểm đúng của bảng ngày đó,
/// không ước tính ngày còn thiếu. Bộ gom chưa đăng tệp lịch sử, nên ngày máy không mở app thì để trống.
@MainActor
@Observable
final class ScoreHistory {
    /// date (yyyy-MM-dd) → khóa skill → điểm.
    private(set) var days: [String: [String: Double]] = [:]
    private let url: URL
    static let window = 30

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("score-history.json")
        if let data = try? Data(contentsOf: url),
           let saved = try? JSONDecoder().decode([String: [String: Double]].self, from: data) {
            days = saved
        }
    }

    func record(_ board: Board) {
        days[board.date] = Dictionary(board.skills.map { ($0.key, $0.score) }, uniquingKeysWith: { a, _ in a })
        // Giữ 30 ngày gần nhất tính tới ngày của bảng.
        let keep = Set(Self.dates(endingAt: board.date))
        days = days.filter { keep.contains($0.key) }
        if let data = try? JSONEncoder().encode(days) { try? data.write(to: url, options: .atomic) }
    }

    /// 30 ô từ 29 ngày trước tới ngày của bảng; nil là ngày không có số.
    func series(for key: String, endingAt date: String) -> [Double?] {
        Self.dates(endingAt: date).map { days[$0]?[key] }
    }

    static func dates(endingAt date: String) -> [String] {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd"
        guard let end = f.date(from: date) else { return [date] }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return (0..<window).reversed().compactMap { back in
            cal.date(byAdding: .day, value: -back, to: end).map(f.string(from:))
        }
    }
}

/// Skill đã lưu, giữ trong máy theo khóa skill của bộ gom.
@MainActor
@Observable
final class SavedSkills {
    private(set) var keys: [String]
    private let defaultsKey = "savedSkillKeys"

    init() {
        keys = UserDefaults.standard.stringArray(forKey: defaultsKey) ?? []
    }

    func contains(_ key: String) -> Bool { keys.contains(key) }

    func toggle(_ key: String) {
        if let i = keys.firstIndex(of: key) { keys.remove(at: i) } else { keys.insert(key, at: 0) }
        UserDefaults.standard.set(keys, forKey: defaultsKey)
    }
}
