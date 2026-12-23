import Foundation

/// Đồng bộ cài đặt của người dùng qua iCloud (kho khóa–giá trị): ngành đã chọn, giờ nhận bảng,
/// thẻ gợi ý và thẻ nhắc thông báo đã tắt. Bản trong máy (UserDefaults, cũng là @AppStorage) là chính,
/// nên không đăng nhập iCloud hoặc bản dựng chưa bật iCloud thì app vẫn chạy như thường.
/// Hai máy cùng đổi một cài đặt thì lần đổi mới nhất thắng.
@MainActor
final class SettingsSync {
    static let shared = SettingsSync()

    static let keys = ["selectedFields", DailyNotification.minutesKey, "todayTipsSeen", "notificationsOffNoteHidden"]

    private let cloud = NSUbiquitousKeyValueStore.default
    private let local = UserDefaults.standard
    /// Giá trị đã gửi lên gần nhất, để biết cài đặt nào vừa đổi trong máy.
    private var lastSeen: [String: String] = [:]
    private var applyingCloud = false

    private init() {}

    func start() {
        for key in Self.keys { lastSeen[key] = Self.text(local.object(forKey: key)) }
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                               object: cloud, queue: .main) { [weak self] note in
            let changed = note.userInfo?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String]
            MainActor.assumeIsolated { self?.pull(changed) }
        }
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification,
                                               object: local, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.pushChanges() }
        }
        cloud.synchronize()
        pull(nil)
    }

    /// Cài đặt nào trong máy vừa đổi thì gửi lên cùng giờ đổi.
    private func pushChanges() {
        guard !applyingCloud else { return }
        let now = Date().timeIntervalSince1970
        for key in Self.keys {
            let value = local.object(forKey: key)
            let text = Self.text(value)
            guard text != lastSeen[key] else { continue }
            lastSeen[key] = text
            local.set(now, forKey: Self.stampKey(key))
            cloud.set(value, forKey: key)
            cloud.set(now, forKey: Self.stampKey(key))
        }
    }

    /// Lấy cài đặt từ iCloud nếu bản đó mới hơn bản trong máy; bản trong máy mới hơn thì gửi lên.
    private func pull(_ changed: [String]?) {
        let keys = changed.map { Set($0).intersection(Self.keys + Self.keys.map(Self.stampKey)) } ?? Set(Self.keys)
        let wanted = Set(keys.map { $0.hasPrefix("syncStamp.") ? String($0.dropFirst("syncStamp.".count)) : $0 })
        for key in Self.keys where wanted.contains(key) {
            let cloudStamp = cloud.double(forKey: Self.stampKey(key))
            let localStamp = local.double(forKey: Self.stampKey(key))
            if let value = cloud.object(forKey: key), cloudStamp > localStamp {
                applyingCloud = true
                local.set(value, forKey: key)
                local.set(cloudStamp, forKey: Self.stampKey(key))
                applyingCloud = false
                lastSeen[key] = Self.text(value)
                if key == DailyNotification.minutesKey { Task { await DailyNotification.schedule() } }
            } else if localStamp > cloudStamp, let value = local.object(forKey: key) {
                cloud.set(value, forKey: key)
                cloud.set(localStamp, forKey: Self.stampKey(key))
            }
        }
    }

    private static func stampKey(_ key: String) -> String { "syncStamp.\(key)" }
    private static func text(_ value: Any?) -> String { value.map { "\($0)" } ?? "" }
}
