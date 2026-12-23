import Foundation
import UserNotifications

/// Thông báo mỗi ngày vào giờ đã chọn (mặc định 8:00), sau khi bộ gom đăng bảng lúc 7:00.
/// Thông báo đặt sẵn trong máy nên chưa biết skill đứng đầu ngày mai; chữ chỉ báo bảng đã có.
enum DailyNotification {
    static let identifier = "skillrank.daily-board"
    static let minutesKey = "dailyBoardMinutes"

    /// Giờ chọn sẵn ở bước thông báo (theo Figma), trước khi lọc theo múi giờ của máy.
    static let standardPresets = [8 * 60, 9 * 60, 12 * 60, 18 * 60]

    /// Bảng ra lúc 7:00 giờ Việt Nam; chừa 15 phút cho bộ gom chạy, nên 7:15 giờ Việt Nam.
    static let vietnam = TimeZone(identifier: "Asia/Ho_Chi_Minh") ?? TimeZone(secondsFromGMT: 7 * 3600)!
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

    /// Đặt lại theo giờ đang chọn, chỉ khi đã có quyền.
    static func schedule() async {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        var allowed = status == .authorized || status == .provisional
        #if os(iOS)
        allowed = allowed || status == .ephemeral
        #endif
        guard allowed else { return }
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        let content = UNMutableNotificationContent()
        content.title = "Today’s SkillRank board is ready"
        content.body = "See which agent skills are hot in your fields today."
        content.sound = .default
        let at = clamped(minutes)
        var when = DateComponents()
        when.hour = at / 60
        when.minute = at % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }
}
