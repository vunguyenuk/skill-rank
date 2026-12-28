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

    init(directory: URL? = nil) {
        let dir = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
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
        let keep = Set(Self.dates(endingAt: days.keys.max() ?? board.date))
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
        cal.timeZone = .gmt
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
    /// Operation clock (distinct from display order); absent in legacy records.
    var lastSavedAt: Date? = nil
    var operation: Date { lastSavedAt ?? savedAt }
    /// Ngành của skill theo bảng (Design, Engineering…). Bản lưu cũ chưa có thì điền khi bảng tải xong.
    var fields: [String]?

    var id: String { key }
}

/// Skill đã lưu, giữ trong máy theo khóa skill của bộ gom. Mới lưu đứng đầu.
/// Bản trong máy (UserDefaults) là chính; có iCloud thì đồng bộ thêm giữa các máy của cùng người.
@MainActor
@Observable
final class SavedSkills {
    private(set) var items: [SavedSkill] = []
    /// Skill đã bỏ lưu và lúc bỏ, để máy khác không thêm lại khi gộp. Giữ 90 ngày.
    private var removed: [String: Date] = [:]
    private let storeKey = "savedSkills.v2"
    private let removedKey = "savedSkills.removed"
    private let cloudKey = "savedSkills.cloud.v1"
    private let legacyKey = "savedSkillKeys"
    private let cloud = NSUbiquitousKeyValueStore.default

    init() {
        #if DEBUG
        if BoardStore.uiTestMode != nil {
            if ProcessInfo.processInfo.environment["SKILLRANK_UI_SAVED"] == "yes" {
                items = BoardStore.uiFixture().skills.prefix(2).map {
                    SavedSkill(key: $0.key, name: $0.name, publisher: $0.publisher,
                               summary: $0.description, savedAt: Date(), fields: $0.fields)
                }
            }
            return
        }
        #endif
        if let data = UserDefaults.standard.data(forKey: storeKey),
           let saved = try? JSONDecoder().decode([SavedSkill].self, from: data) {
            items = saved
        } else if let keys = UserDefaults.standard.stringArray(forKey: legacyKey) {
            // Bản trước chỉ lưu khóa; tên và mô tả điền lại khi bảng tải xong.
            items = keys.map { SavedSkill(key: $0, name: $0, publisher: nil, summary: nil, savedAt: Date(), fields: nil) }
            persist()
        }
        if let data = UserDefaults.standard.data(forKey: removedKey),
           let r = try? JSONDecoder().decode([String: Date].self, from: data) {
            removed = r
        }
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                               object: cloud, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.mergeFromCloud() }
        }
        cloud.synchronize()
        mergeFromCloud()
    }

    /// Bản trên iCloud chỉ giữ khóa skill và lúc lưu (nhỏ, xa mức 1 MB của iCloud).
    /// Tên và mô tả lấy lại từ bảng khi máy kia mở app.
    struct CloudEntry: Codable, Equatable {
        let key: String
        let savedAt: Date
        var lastSavedAt: Date? = nil
        var operation: Date { lastSavedAt ?? savedAt }
    }

    /// Gộp với bản trên iCloud: hợp hai danh sách, trừ skill đã bỏ lưu sau lần lưu.
    func mergeFromCloud() {
        let cloudItems = cloud.data(forKey: cloudKey).flatMap { try? JSONDecoder().decode([CloudEntry].self, from: $0) } ?? []
        let cloudRemoved = cloud.data(forKey: removedKey).flatMap { try? JSONDecoder().decode([String: Date].self, from: $0) } ?? [:]
        guard !cloudItems.isEmpty || !cloudRemoved.isEmpty else {
            if !items.isEmpty || !removed.isEmpty { pushToCloud() }
            return
        }
        let merged = Self.merge(local: items, localRemoved: removed, cloud: cloudItems, cloudRemoved: cloudRemoved)
        let changedLocal = merged.items != items || merged.removed != removed
        let changedCloud = merged.items.map(Self.entry) != cloudItems || merged.removed != cloudRemoved
        items = merged.items
        removed = merged.removed
        if changedLocal { saveLocal() }
        if changedCloud { pushToCloud() }
    }

    static func entry(_ s: SavedSkill) -> CloudEntry { CloudEntry(key: s.key, savedAt: s.savedAt, lastSavedAt: s.lastSavedAt) }

    static func merge(local: [SavedSkill], localRemoved: [String: Date], cloud: [CloudEntry], cloudRemoved: [String: Date],
                      now: Date = Date()) -> (items: [SavedSkill], removed: [String: Date]) {
        let cutoff = now.addingTimeInterval(-90 * 24 * 3600)
        var removed = localRemoved.merging(cloudRemoved) { max($0, $1) }.filter { $0.value > cutoff }
        let localByKey = Dictionary(local.map { ($0.key, $0) }, uniquingKeysWith: { a, b in
            a.operation >= b.operation ? a : b
        })
        let entries = local.map(Self.entry) + cloud
        let valid = entries.filter { entry in
            removed[entry.key].map { $0 < entry.operation } ?? true
        }
        let items = Dictionary(grouping: valid, by: \.key).compactMap { key, versions -> SavedSkill? in
            guard let order = versions.map(\.savedAt).min(), let operation = versions.map(\.operation).max() else { return nil }
            let metadata = localByKey[key]
            let fallback = key.split(separator: "/").last.map(String.init) ?? key
            return SavedSkill(key: key, name: metadata?.name ?? fallback, publisher: metadata?.publisher,
                              summary: metadata?.summary, savedAt: order,
                              lastSavedAt: operation == order ? nil : operation, fields: metadata?.fields)
        }.sorted { a, b in
            a.savedAt == b.savedAt ? a.key < b.key : a.savedAt > b.savedAt
        }
        // A genuine re-save carries its latest operation even after dropping the tombstone.
        for item in items { removed[item.key] = nil }
        return (items, removed)
    }

    var keys: [String] { items.map(\.key) }

    /// Khóa skill đã lưu, đọc thẳng từ máy (dùng khi chạy nền, lúc chưa có giao diện).
    nonisolated static func storedKeys() -> [String] {
        guard let data = UserDefaults.standard.data(forKey: "savedSkills.v2"),
              let saved = try? JSONDecoder().decode([SavedSkill].self, from: data) else { return [] }
        return saved.map(\.key)
    }

    func contains(_ key: String) -> Bool { items.contains { $0.key == key } }

    func toggle(_ skill: BoardSkill) {
        if contains(skill.key) { remove(skill.key) } else { add(skill) }
    }

    func add(_ skill: BoardSkill) {
        guard !contains(skill.key) else { return }
        items.insert(SavedSkill(key: skill.key, name: skill.name, publisher: skill.publisher,
                                summary: skill.description, savedAt: Date(), fields: skill.fields), at: 0)
        removed[skill.key] = nil
        persist()
    }

    /// Bỏ lưu; trả lại mục và vị trí để nút Undo đặt lại đúng chỗ.
    @discardableResult
    func remove(_ key: String) -> (item: SavedSkill, index: Int)? {
        guard let i = items.firstIndex(where: { $0.key == key }) else { return nil }
        let item = items.remove(at: i)
        removed[key] = Date()
        persist()
        return (item, i)
    }

    func restore(_ item: SavedSkill, at index: Int) {
        guard !contains(item.key) else { return }
        // Bấm Undo: lưu lại với giờ mới để máy khác không coi là đã bỏ.
        let back = SavedSkill(key: item.key, name: item.name, publisher: item.publisher,
                              summary: item.summary, savedAt: item.savedAt, lastSavedAt: Date(), fields: item.fields)
        items.insert(back, at: min(index, items.count))
        removed[item.key] = nil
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
        // Chỉ đổi chữ, không đổi khóa hay lúc lưu, nên bản trên iCloud giữ nguyên.
        if changed { saveLocal() }
    }

    private func persist() {
        #if DEBUG
        if BoardStore.uiTestMode != nil { return }
        #endif
        saveLocal()
        pushToCloud()
    }

    private func saveLocal() {
        #if DEBUG
        if BoardStore.uiTestMode != nil { return }
        #endif
        if let data = try? JSONEncoder().encode(items) { UserDefaults.standard.set(data, forKey: storeKey) }
        if let data = try? JSONEncoder().encode(removed) { UserDefaults.standard.set(data, forKey: removedKey) }
    }

    /// Không có iCloud (chưa đăng nhập, hoặc bản dựng chưa bật iCloud) thì lệnh này không làm gì.
    private func pushToCloud() {
        if let data = try? JSONEncoder().encode(items.map(Self.entry)) { cloud.set(data, forKey: cloudKey) }
        if let data = try? JSONEncoder().encode(removed) { cloud.set(data, forKey: removedKey) }
    }
}


/// Visible chart domain: start at the first real score, keep every subsequent day,
/// including gaps and missing days at the latest end. Never interpolate missing data.
struct ScorePlotWindow {
    let startIndex: Int?
    let values: [Double?]

    init(_ series: [Double?]) {
        startIndex = series.firstIndex { $0 != nil }
        if let startIndex {
            values = Array(series[startIndex...])
        } else {
            values = []
        }
    }
}
