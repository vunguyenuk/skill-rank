import SwiftUI
import BackgroundTasks
import UserNotifications
import OSLog

/// Tải bảng mới khi iPhone cho app chạy nền (sau 7:15 giờ Việt Nam), để đặt thông báo hằng ngày có nội dung
/// trước giờ người dùng chọn. iPhone tự quyết lúc nào chạy; nếu không kịp chạy trước giờ đó thì hôm ấy không gửi.
enum BackgroundRefresh {
    private static let logger = Logger(subsystem: "com.vunguyenuk.skillrank", category: "BackgroundRefresh")
    static let identifier = "com.vunguyenuk.skillrank.board-refresh"

    /// Xin chạy lần tới, không sớm hơn lúc bảng tiếp theo có thể ra.
    static func submit(after generatedAt: String?) {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = generatedAt.flatMap(BoardStore.nextBoardExpected(after:)) ?? Date().addingTimeInterval(3600)
        do { try BGTaskScheduler.shared.submit(request) }
        catch { logger.error("Background refresh scheduling failed: \(error.localizedDescription, privacy: .private)") }
    }

    /// Việc chạy nền: tải latest.json, đặt thông báo, rồi xin lượt sau.
    static func run() async {
        var request = URLRequest(url: BoardStore.latestURL)
        request.timeoutInterval = BoardStore.requestTimeout
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let board = try? JSONDecoder().decode(Board.self, from: data),
              board.revision != nil else {
            submit(after: nil)
            return
        }
        await DailyNotification.prepare(for: board)
        await SavedWatch.run(board: board, savedKeys: SavedSkills.storedKeys())
        submit(after: board.generatedAt)
    }
}

/// Chạm vào thông báo hằng ngày: mở trang chi tiết của skill được nêu.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    /// Mã skill chờ mở khi giao diện chưa sẵn sàng (app vừa mở từ thông báo).
    private var pending: (key: String, safetyAlert: Bool)?
    var onOpenSkill: ((String, Bool) -> Void)? {
        didSet {
            if let pending, let onOpenSkill {
                self.pending = nil
                onOpenSkill(pending.key, pending.safetyAlert)
            }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let key = response.notification.request.content.userInfo["skillKey"] as? String else { return }
        let safetyAlert = response.notification.request.identifier.hasPrefix("skillrank.saved-watch.")
        await MainActor.run {
            if let onOpenSkill { onOpenSkill(key, safetyAlert) } else { pending = (key, safetyAlert) }
        }
    }

    /// Đang mở app đúng giờ gửi vẫn hiện thông báo.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
