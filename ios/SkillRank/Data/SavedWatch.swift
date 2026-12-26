import Foundation
import UserNotifications

/// Theo dõi skill đã lưu (Vu 25/12, "Làm cả 3"): khi bảng mới cho thấy một bên kiểm an toàn của skills.sh
/// đổi kết quả của skill đã lưu sang "warn" hoặc "fail", gửi một thông báo ngay trên máy.
/// Chỉ dùng kết quả kiểm an toàn có trong latest.json; bộ gom chưa ghi phiên bản skill nên chưa báo bản mới.
/// Lần đầu thấy kết quả của skill đang xếp hạng thì chỉ ghi nhớ; cảnh báo trong feed độc lập vẫn được báo.
enum SavedWatch {
    static let enabledKey = "savedWatchOn"
    static let seenKey = "savedWatch.seen.v1"
    private static let lastBoardDateKey = "savedWatch.lastBoardDate"
    private static let lastGeneratedAtKey = "savedWatch.lastGeneratedAt"

    /// Bật sẵn; vẫn chỉ gửi khi người dùng đã cho phép thông báo.
    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }

    /// Kết quả đã thấy lần trước: khóa skill → bên kiểm → pass/warn/fail.
    typealias Seen = [String: [String: String]]

    struct Alert: Equatable {
        let skillKey: String
        let boardDate: String
        let title: String
        let body: String
    }

    /// Ưu tiên cảnh báo độc lập: backend loại skill có warn/fail khỏi Top 50.
    /// Không thấy kết quả mới không có nghĩa là an toàn. Giữ các trạng thái đã biết khi nguồn thiếu.
    static func check(board: Board, savedKeys: [String], seen: Seen) -> (alerts: [Alert], seen: Seen) {
        var next = seen.filter { savedKeys.contains($0.key) }
        var alerts: [Alert] = []
        for key in Set(savedKeys).sorted() {
            let notice = board.safetyNotice(for: key)
            let skill = board.skills.first { $0.key == key }
            guard let results = notice?.audit.results ?? skill?.audit?.results,
                  !results.isEmpty else { continue }
            let before = seen[key] ?? [:]
            let now = Dictionary(results.map { ($0.provider, $0.status.lowercased()) },
                                 uniquingKeysWith: { rankOf($0) >= rankOf($1) ? $0 : $1 })
            next[key] = before.merging(now) { _, new in new }
            // Khi cảnh báo đến từ feed độc lập, skill đã lưu có thể đã rời bảng trước khi
            // app từng ghi nhớ kết quả. Vẫn báo lần đầu nếu phát hiện warn/fail thật.
            guard notice != nil || seen[key] != nil else { continue }
            let worse = results.filter { r in
                let status = r.status.lowercased()
                return (status == "warn" || status == "fail")
                    && rankOf(status) > rankOf(before[r.provider] ?? "")
            }.sorted { rankOf($0.status) > rankOf($1.status) }
            guard let top = worse.first else { continue }
            let name = notice?.name ?? skill?.name ?? key
            alerts.append(Alert(skillKey: key, boardDate: board.date,
                                title: L10n.choose("Safety check changed: \(name)", "Thay đổi kiểm tra an toàn: \(name)"),
                                body: body(top: top, others: worse.count - 1)))
        }
        return (alerts, next)
    }

    private static func rankOf(_ status: String) -> Int {
        switch status.lowercased() {
        case "fail": return 2
        case "warn": return 1
        default: return 0
        }
    }

    private static func body(top: AuditResult, others: Int) -> String {
        let word = top.status.lowercased() == "fail" ? "Fail" : "Warn"
        let more = others > 0 ? L10n.choose(" (and \(others) more)", " (và \(others) kết quả khác)") : ""
        return L10n.choose("\(top.provider)\(more) now says \(word) on skills.sh. Review the warning in Saved before you use it.", "\(top.provider)\(more) hiện báo \(word) trên skills.sh. Xem cảnh báo trong mục Đã lưu trước khi dùng.")
    }

    static var seen: Seen {
        guard let data = UserDefaults.standard.data(forKey: seenKey) else { return [:] }
        return (try? JSONDecoder().decode(Seen.self, from: data)) ?? [:]
    }

    /// Gọi mỗi khi có bảng mới (mở app, chạy nền). Luôn ghi nhớ kết quả mới; chỉ gửi khi đang bật và có quyền.
    @MainActor
    static func run(board: Board, savedKeys: [String]) async {
        // Bản tải nền cũ không được ghi đè trạng thái đã đọc từ bản mới hơn.
        let defaults = UserDefaults.standard
        let lastDate = defaults.string(forKey: lastBoardDateKey) ?? ""
        let lastGeneratedAt = defaults.string(forKey: lastGeneratedAtKey) ?? ""
        guard board.date >= lastDate,
              board.date != lastDate || board.generatedAt >= lastGeneratedAt else { return }
        defaults.set(board.date, forKey: lastBoardDateKey)
        defaults.set(board.generatedAt, forKey: lastGeneratedAtKey)
        let result = check(board: board, savedKeys: savedKeys, seen: seen)
        if let data = try? JSONEncoder().encode(result.seen) { UserDefaults.standard.set(data, forKey: seenKey) }
        guard isEnabled, !result.alerts.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        var allowed = status == .authorized || status == .provisional
        #if os(iOS)
        allowed = allowed || status == .ephemeral
        #endif
        guard allowed else { return }
        for alert in result.alerts {
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = .default
            content.userInfo = ["skillKey": alert.skillKey]
            let id = "skillrank.saved-watch.\(alert.skillKey).\(alert.boardDate)"
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
}
