import Foundation
import UserNotifications

/// Thông báo mỗi ngày vào giờ đã chọn (mặc định 8:00), sau khi bộ gom đăng bảng lúc 7:00.
/// Thông báo đặt sẵn trong máy nên chưa biết skill đứng đầu ngày mai; chữ chỉ báo bảng đã có.
enum DailyNotification {
    static let identifier = "skillrank.daily-board"
    static let minutesKey = "dailyBoardMinutes"

    /// Giờ chọn sẵn ở bước thông báo. Sớm nhất 8:00 vì bảng ra lúc đó.
    static let presets = [8 * 60, 9 * 60, 12 * 60, 18 * 60]
    static let earliest = 8 * 60

    static func label(_ minutes: Int) -> String { String(format: "%d:%02d", minutes / 60, minutes % 60) }

    /// Đã có quyền gửi thông báo chưa.
    static func isOn() async -> Bool {
        let s = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return s == .authorized || s == .provisional || s == .ephemeral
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
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        let content = UNMutableNotificationContent()
        content.title = "Today’s SkillRank board is ready"
        content.body = "See which agent skills are hot in your fields today."
        content.sound = .default
        var when = DateComponents()
        when.hour = minutes / 60
        when.minute = minutes % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }
}
