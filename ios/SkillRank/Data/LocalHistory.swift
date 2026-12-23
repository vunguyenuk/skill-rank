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

/// Một skill đã lưu: giữ tên và mô tả lúc lưu, để tab Saved vẫn hiện đúng khi skill rời bảng.
struct SavedSkill: Codable, Equatable, Identifiable {
    let key: String
    var name: String
    var publisher: String?
    var summary: String?
    let savedAt: Date
    /// Ngành của skill theo bảng (Design, Engineering…). Bản lưu cũ chưa có thì điền khi bảng tải xong.
    var fields: [String]?

    var id: String { key }
}

/// Skill đã lưu, giữ trong máy theo khóa skill của bộ gom. Mới lưu đứng đầu.
@MainActor
@Observable
final class SavedSkills {
    private(set) var items: [SavedSkill] = []
    private let storeKey = "savedSkills.v2"
    private let legacyKey = "savedSkillKeys"

    init() {
        if let data = UserDefaults.standard.data(forKey: storeKey),
           let saved = try? JSONDecoder().decode([SavedSkill].self, from: data) {
            items = saved
        } else if let keys = UserDefaults.standard.stringArray(forKey: legacyKey) {
            // Bản trước chỉ lưu khóa; tên và mô tả điền lại khi bảng tải xong.
            items = keys.map { SavedSkill(key: $0, name: $0, publisher: nil, summary: nil, savedAt: Date(), fields: nil) }
            persist()
        }
    }

    var keys: [String] { items.map(\.key) }

    func contains(_ key: String) -> Bool { items.contains { $0.key == key } }

    func toggle(_ skill: BoardSkill) {
        if contains(skill.key) { remove(skill.key) } else { add(skill) }
    }

    func add(_ skill: BoardSkill) {
        guard !contains(skill.key) else { return }
        items.insert(SavedSkill(key: skill.key, name: skill.name, publisher: skill.publisher,
                                summary: skill.description, savedAt: Date(), fields: skill.fields), at: 0)
        persist()
    }

    /// Bỏ lưu; trả lại mục và vị trí để nút Undo đặt lại đúng chỗ.
    @discardableResult
    func remove(_ key: String) -> (item: SavedSkill, index: Int)? {
        guard let i = items.firstIndex(where: { $0.key == key }) else { return nil }
        let item = items.remove(at: i)
        persist()
        return (item, i)
    }

    func restore(_ item: SavedSkill, at index: Int) {
        guard !contains(item.key) else { return }
        items.insert(item, at: min(index, items.count))
        persist()
    }

    /// Cập nhật tên, mô tả và ngành theo bảng mới nhất (chỉ chữ, không đổi thứ tự).
    func refresh(from board: Board) {
        var changed = false
        for i in items.indices {
            guard let s = board.skills.first(where: { $0.key == items[i].key }) else { continue }
            if items[i].name != s.name || items[i].summary != s.description || items[i].publisher != s.publisher || items[i].fields != s.fields {
                items[i].name = s.name; items[i].summary = s.description; items[i].publisher = s.publisher; items[i].fields = s.fields
                changed = true
            }
        }
        if changed { persist() }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) { UserDefaults.standard.set(data, forKey: storeKey) }
    }
}
