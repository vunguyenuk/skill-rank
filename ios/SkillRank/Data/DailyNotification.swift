import Foundation
import UserNotifications
import OSLog

/// Thông báo hằng ngày có nội dung (US-04, 24/12): khi bảng mới có skill vào top 10 mà hôm trước chưa có,
/// đến giờ người dùng chọn thì gửi một thông báo nêu skill đó. Không có skill mới vào top 10 thì không gửi.
/// Chưa có máy chủ gửi thông báo (cần tài khoản Apple Developer), nên app tự tải bảng mới (lúc mở app hoặc khi
/// iPhone cho chạy nền) rồi đặt một thông báo một lần cho giờ đã chọn của hôm nay.
enum DailyNotification {
    static let identifier = "skillrank.daily-board"
    static let planKey = "dailyNotificationPlan"
    static let minutesKey = "dailyBoardMinutes"

    /// Giờ chọn sẵn ở bước thông báo (theo Figma), trước khi lọc theo múi giờ của máy.
    static let standardPresets = [8 * 60, 9 * 60, 12 * 60, 18 * 60]

    /// Bảng ra lúc 7:00 giờ Việt Nam; chừa 15 phút cho bộ gom chạy, nên 7:15 giờ Việt Nam.
    static let vietnam = TimeZone(identifier: "Asia/Ho_Chi_Minh") ?? TimeZone(secondsFromGMT: 7 * 3600) ?? .gmt
    static let boardReadyMinuteVN = 7 * 60 + 15

    /// Giờ (phút trong ngày, giờ của máy) mà lúc đó bảng mới nhất đã là bảng của hôm nay.
    /// Việt Nam: 7:15. Nhật: 9:15. Châu Mỹ: cả ngày (bảng đã ra từ chiều hôm trước).
    static func isAllowed(_ minute: Int, in tz: TimeZone = .current, on day: Date = Date()) -> Bool {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = tz
        guard let at = local.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day) else { return true }
        // Bảng của ngày D (giờ Việt Nam) ra lúc 7:15 ngày D, nên lúc "at" bảng mới nhất là của ngày (at − 7:15) ở Việt Nam.
        let newestBoardDate = dayString(at.addingTimeInterval(-Double(boardReadyMinuteVN) * 60), in: vietnam)
        return newestBoardDate >= dayString(at, in: tz)
    }

    /// Phút sớm nhất trong ngày được chọn (bước 15 phút).
    static func earliestAllowed(in tz: TimeZone = .current, on day: Date = Date()) -> Int {
        stride(from: 0, to: 24 * 60, by: 15).first { isAllowed($0, in: tz, on: day) } ?? 0
    }

    /// Các giờ hiện ở bảng chọn: giờ chọn sẵn từ giờ sớm nhất trở đi; giờ sớm nhất muộn hơn 8:00
    /// (ví dụ Nhật 9:15) thì thêm chính giờ đó lên đầu.
    static func presets(in tz: TimeZone = .current, on day: Date = Date()) -> [Int] {
        let first = earliestAllowed(in: tz, on: day)
        var out = standardPresets.filter { $0 >= first }
        if first > standardPresets[0], !out.contains(first) { out.insert(first, at: 0) }
        return out
    }

    /// Giờ nào là "lúc bảng ra": giờ đầu tiên của bảng chọn, nếu cách lúc bảng ra không quá 1 giờ.
    static func boardOutPreset(in tz: TimeZone = .current, on day: Date = Date()) -> Int? {
        let first = earliestAllowed(in: tz, on: day)
        guard first > 0, let top = presets(in: tz, on: day).first, top - first <= 60 else { return nil }
        return top
    }

    /// Giờ đã lưu mà sớm hơn giờ được chọn (ví dụ đổi múi giờ) thì dời tới giờ đầu tiên của bảng chọn.
    static func clamped(_ minute: Int, in tz: TimeZone = .current, on day: Date = Date()) -> Int {
        isAllowed(minute, in: tz, on: day) ? minute : (presets(in: tz, on: day).first ?? minute)
    }

    private static func dayString(_ date: Date, in tz: TimeZone) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = tz
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    static func label(_ minutes: Int) -> String { String(format: "%d:%02d", minutes / 60, minutes % 60) }

    /// Đã có quyền gửi thông báo chưa.
    static func isOn() async -> Bool {
        let s = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        #if os(iOS)
        if s == .ephemeral { return true }
        #endif
        return s == .authorized || s == .provisional
    }

    /// Người dùng đã từ chối trong hộp hỏi của iPhone (chỉ còn cách mở Settings).
    static func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    static var minutes: Int {
        let v = UserDefaults.standard.object(forKey: minutesKey) as? Int
        return v ?? 8 * 60
    }

    /// Hỏi quyền; trả về true nếu người dùng cho phép.
    static func requestAndSchedule() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        if granted { await schedule() }
        return granted
    }

    /// Nội dung thông báo cho một bảng, lấy đúng số trong latest.json.
    struct Message: Codable, Equatable {
        let boardDate: String
        let skillKey: String
        let title: String
        let body: String
    }

    /// Skill vào top 10 hôm nay mà hôm qua chưa ở top 10: chưa có trên bảng hôm qua (isNew), hoặc hạng hôm qua
    /// (hạng hôm nay + rankChange) lớn hơn 10. Bảng đầu tiên chưa có hôm qua để so nên không có. Bỏ skill có
    /// bên kiểm ghi "fail" như Today. Nhiều skill thì nêu skill hạng cao nhất và thêm " and N more".
    static func message(for board: Board) -> Message? {
        guard !board.firstDay else { return nil }
        let entries = board.skills
            .filter { s in
                guard s.rank >= 1, s.rank <= 10, !s.hasFailedAudit else { return false }
                if s.isNew { return true }
                guard let change = s.rankChange else { return false }
                return s.rank + change > 10
            }
            .sorted { $0.rank < $1.rank }
        guard let top = entries.first else { return nil }
        let more = entries.count - 1
        return Message(boardDate: board.date, skillKey: top.key,
                       title: L10n.choose("New in the top 10: \(top.name)", "Mới vào Top 10: \(top.name)") + (more > 0 ? L10n.choose(" and \(more) more", " và \(more) skill khác") : ""),
                       body: L10n.choose("Up to #\(top.rank) today with a hot score of \(scoreText(top.score)). See why it’s rising.", "Hôm nay lên #\(top.rank) với điểm xu hướng \(scoreText(top.score)). Xem lý do tăng hạng."))
    }

    /// Điểm tối đa 3 số lẻ, bỏ số 0 thừa, giống số trên bảng trong app (8.408, 8.77).
    static func scoreText(_ x: Double) -> String {
        var s = String(format: "%.3f", x)
        while s.contains(".") && (s.hasSuffix("0") || s.hasSuffix(".")) { s.removeLast() }
        return s
    }

    /// Kế hoạch cho bảng mới nhất đã đọc: có nội dung, hoặc không gửi (message nil).
    struct Plan: Codable, Equatable {
        let boardDate: String
        let generatedAt: String?
        let message: Message?
    }

    static func nextPlan(for board: Board, previous: Plan?) -> Plan? {
        guard let revision = board.revision else { return previous }
        if let previous {
            if previous.boardDate > board.date { return previous }
            if let old = BoardRevision(day: previous.boardDate, generatedAt: previous.generatedAt ?? ""), revision < old {
                return previous
            }
        }
        return Plan(boardDate: board.date, generatedAt: board.generatedAt, message: message(for: board))
    }

    private static let logger = Logger(subsystem: "com.vunguyenuk.skillrank", category: "DailyNotification")
    @MainActor private static var schedulingTask: Task<Void, Never>?
    @MainActor private static var schedulingID = UUID()

    static var plan: Plan? {
        guard let data = UserDefaults.standard.data(forKey: planKey) else { return nil }
        return try? JSONDecoder().decode(Plan.self, from: data)
    }

    /// Gọi mỗi khi có bảng mới (mở app, chạy nền): lưu nội dung rồi đặt lại thông báo.
    @MainActor
    static func prepare(for board: Board, now: Date = Date()) async {
        if let p = nextPlan(for: board, previous: plan), p != plan {
            do { UserDefaults.standard.set(try JSONEncoder().encode(p), forKey: planKey) }
            catch { logger.error("Could not persist daily plan: \(error.localizedDescription, privacy: .private)") }
        }
        await schedule(now: now)
    }

    /// Lúc gửi hôm nay theo giờ đã chọn, chỉ khi giờ đó chưa qua và lúc đó bảng này vẫn là bảng mới nhất.
    static func fireDate(for boardDate: String, minute: Int, now: Date = Date(), in tz: TimeZone = .current) -> Date? {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = tz
        guard let at = local.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: now), at > now else { return nil }
        let newest = dayString(at.addingTimeInterval(-Double(boardReadyMinuteVN) * 60), in: vietnam)
        return newest == boardDate ? at : nil
    }

    /// Đặt lại theo giờ đang chọn, chỉ khi đã có quyền. Bỏ thông báo lặp lại cũ ("board is ready").
    @MainActor
    static func schedule(now: Date = Date()) async {
        // Notification center operations are async; serialize them so an old request
        // cannot complete after a newer permission/time/board change.
        let predecessor = schedulingTask
        let id = UUID()
        schedulingID = id
        let task = Task { @MainActor in
            await predecessor?.value
            await scheduleLatest(now: now)
        }
        schedulingTask = task
        await task.value
        if schedulingID == id { schedulingTask = nil }
    }

    @MainActor
    private static func scheduleLatest(now: Date) async {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        var allowed = status == .authorized || status == .provisional
        #if os(iOS)
        allowed = allowed || status == .ephemeral
        #endif
        guard allowed else { return }
        guard let p = plan, let msg = p.message,
              let at = fireDate(for: p.boardDate, minute: clamped(minutes, on: now), now: now) else {
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            return
        }
        let content = UNMutableNotificationContent()
        content.title = msg.title
        content.body = msg.body
        content.sound = .default
        content.userInfo = ["skillKey": msg.skillKey]
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let when = cal.dateComponents([.year, .month, .day, .hour, .minute], from: at)
        let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: false)
        do {
            // Same identifier replaces the pending request; no remove/add gap on success.
            try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        } catch {
            // Never deliver an obsolete plan after replacement failed. The persisted plan
            // is retried on activation, permission/time changes and background refresh.
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            logger.error("Daily notification scheduling failed: \(error.localizedDescription, privacy: .private)")
        }
    }
}
