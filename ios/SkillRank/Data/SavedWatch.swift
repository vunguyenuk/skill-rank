import Foundation
import UserNotifications

/// Theo dõi skill đã lưu (Vu 25/12, "Làm cả 3"): khi bảng mới cho thấy một bên kiểm an toàn của skills.sh
/// đổi kết quả của skill đã lưu sang "warn" hoặc "fail", gửi một thông báo ngay trên máy.
/// Chỉ dùng kết quả kiểm an toàn có trong latest.json; bộ gom chưa ghi phiên bản skill nên chưa báo bản mới.
/// Lần đầu thấy một skill thì chỉ ghi nhớ, không báo, vì người dùng đã thấy kết quả đó ở trang chi tiết khi lưu.
enum SavedWatch {
    static let enabledKey = "savedWatchOn"
    static let seenKey = "savedWatch.seen.v1"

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

    /// So bảng mới với lần trước cho các skill đã lưu. Trả về thông báo cần gửi và bản ghi nhớ mới.
    /// Skill đã lưu nhưng không có trên bảng hôm nay, hoặc chưa có kết quả kiểm, thì giữ bản ghi cũ.
    static func check(board: Board, savedKeys: [String], seen: Seen) -> (alerts: [Alert], seen: Seen) {
        var next = seen.filter { savedKeys.contains($0.key) }
        var alerts: [Alert] = []
        for key in savedKeys {
            guard let skill = board.skills.first(where: { $0.key == key }),
                  let results = skill.audit?.results, !results.isEmpty else { continue }
            let now = Dictionary(results.map { ($0.provider, $0.status.lowercased()) }, uniquingKeysWith: { a, _ in a })
            defer { next[key] = now }
            guard let before = seen[key] else { continue }
            let worse = results
                .filter { r in
                    let s = r.status.lowercased()
                    return (s == "warn" || s == "fail") && before[r.provider] != s
                }
                .sorted { rankOf($0.status) > rankOf($1.status) }
            guard let top = worse.first else { continue }
            alerts.append(Alert(skillKey: key, boardDate: board.date,
                                title: "Safety check changed: \(skill.name)",
                                body: body(top: top, others: worse.count - 1)))
        }
        return (alerts, next)
    }

    private static func rankOf(_ status: String) -> Int { status.lowercased() == "fail" ? 2 : 1 }

    private static func body(top: AuditResult, others: Int) -> String {
        let word = top.status.lowercased() == "fail" ? "Fail" : "Warn"
        let more = others > 0 ? " (and \(others) more)" : ""
        return "\(top.provider)\(more) now says \(word) on skills.sh. Check the details before you use it."
    }

    static var seen: Seen {
        guard let data = UserDefaults.standard.data(forKey: seenKey) else { return [:] }
        return (try? JSONDecoder().decode(Seen.self, from: data)) ?? [:]
    }

    /// Gọi mỗi khi có bảng mới (mở app, chạy nền). Luôn ghi nhớ kết quả mới; chỉ gửi khi đang bật và có quyền.
    static func run(board: Board, savedKeys: [String]) async {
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
