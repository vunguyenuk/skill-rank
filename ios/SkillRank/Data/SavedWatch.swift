import Foundation
import UserNotifications
import OSLog

/// Theo dõi skill đã lưu (Vu 25/12, "Làm cả 3"): khi bảng mới cho thấy một bên kiểm an toàn của skills.sh
/// đổi kết quả của skill đã lưu sang "warn" hoặc "fail", gửi một thông báo ngay trên máy.
/// Chỉ dùng kết quả kiểm an toàn có trong latest.json; bộ gom chưa ghi phiên bản skill nên chưa báo bản mới.
/// Lần đầu thấy kết quả của skill đang xếp hạng thì chỉ ghi nhớ; cảnh báo trong feed độc lập vẫn được báo.
enum SavedWatch {
    static let enabledKey = "savedWatchOn"
    static let seenKey = "savedWatch.seen.v1"
    private static let lastBoardDateKey = "savedWatch.lastBoardDate"
    private static let lastGeneratedAtKey = "savedWatch.lastGeneratedAt"

    /// Skill đã lưu mà người dùng tắt kiểm hằng ngày (Settings › Daily updates, 30/12).
    static let excludedKey = "savedWatch.excluded.v1"

    /// Lưu thành một chuỗi, mỗi dòng một khóa skill, để màn Settings theo dõi được bằng @AppStorage.
    static func decodeExcluded(_ raw: String) -> Set<String> {
        Set(raw.split(separator: "\n").map(String.init).filter { !$0.isEmpty })
    }

    static func encodeExcluded(_ keys: Set<String>) -> String {
        keys.sorted().joined(separator: "\n")
    }

    static var excluded: Set<String> {
        decodeExcluded(UserDefaults.standard.string(forKey: excludedKey) ?? "")
    }

    /// Skill đã lưu còn bật kiểm hằng ngày.
    static func watchedKeys(_ savedKeys: [String], excluded: Set<String> = excluded) -> [String] {
        savedKeys.filter { !excluded.contains($0) }
    }

    /// Bật sẵn; vẫn chỉ gửi khi người dùng đã cho phép thông báo.
    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }

    /// Kết quả đã thấy lần trước: khóa skill → bên kiểm → pass/warn/fail.
    typealias Seen = [String: [String: String]]

    struct Alert: Codable, Equatable {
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

    /// Bản SKILL.md đã thấy lần trước của từng skill đã lưu: khóa skill → dấu vân tay.
    typealias VersionSeen = [String: String]

    /// Skill đã lưu có bản SKILL.md mới (dấu vân tay khác lần trước) mà bản mới thêm dòng lệnh terminal
    /// hoặc xin thêm quyền công cụ (allowed-tools). Đo bằng sổ phiên bản bộ gom gắn trên bảng; lần đầu thấy chỉ ghi nhớ.
    static func checkVersions(board: Board, savedKeys: [String], seen: VersionSeen) -> (alerts: [Alert], seen: VersionSeen) {
        var next = seen.filter { savedKeys.contains($0.key) }
        var alerts: [Alert] = []
        for key in Set(savedKeys).sorted() {
            guard let skill = board.skills.first(where: { $0.key == key }),
                  let current = skill.skillMd?.fingerprint ?? skill.versions.first?.fingerprint else { continue }
            let previous = seen[key]
            next[key] = current
            guard let previous, previous != current,
                  let newVersion = skill.versions.first(where: { $0.fingerprint == current }),
                  let oldVersion = skill.versions.first(where: { $0.fingerprint == previous }) else { continue }
            let change = Evidence.versionChange(from: oldVersion, to: newVersion)
            guard change.addsRisk else { continue }
            var parts: [String] = []
            if change.addedTerminalLines > 0 {
                let n = change.addedTerminalLines
                parts.append(L10n.choose("\(n) more terminal command line\(n == 1 ? "" : "s")", "thêm \(n) dòng lệnh terminal"))
            }
            if !change.addedTools.isEmpty {
                parts.append(L10n.choose("asks for new tools: ", "xin thêm quyền: ") + change.addedTools.joined(separator: ", "))
            }
            alerts.append(Alert(skillKey: key, boardDate: board.date,
                                title: L10n.choose("New SKILL.md: \(skill.name)", "SKILL.md mới: \(skill.name)"),
                                body: L10n.choose("The new version ", "Bản mới ") + parts.joined(separator: L10n.choose(" and ", " và "))
                                    + L10n.choose(". Read it in Watch before you update.", ". Xem trong mục Theo dõi trước khi cập nhật.")))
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

    private static let stateKey = "savedWatch.delivery.v2"
    private static let logger = Logger(subsystem: "com.vunguyenuk.skillrank", category: "SavedWatch")
    @MainActor private static var deliveryTask: Task<Void, Never>?
    @MainActor private static var deliveryID = UUID()

    static var seen: Seen {
        guard let data = UserDefaults.standard.data(forKey: seenKey) else { return [:] }
        return (try? JSONDecoder().decode(Seen.self, from: data)) ?? [:]
    }

    /// Persist the observation and the unsent outbox together. A failed add must
    /// not mark an alert delivered. Old state is migrated from the previous seen key.
    struct DeliveryState: Codable, Equatable {
        var seen: Seen = [:]
        var pending: [String: Alert] = [:]
        /// Tuỳ chọn để đọc được trạng thái đã lưu của bản app trước (chưa có hai trường này).
        var versionSeen: VersionSeen? = nil
        var pendingVersions: [String: Alert]? = nil

        mutating func observe(board: Board, savedKeys: [String], enabled: Bool) {
            let result = SavedWatch.check(board: board, savedKeys: savedKeys, seen: seen)
            seen = result.seen
            let versions = SavedWatch.checkVersions(board: board, savedKeys: savedKeys, seen: versionSeen ?? [:])
            versionSeen = versions.seen
            var outbox = (pendingVersions ?? [:]).filter { savedKeys.contains($0.key) }
            for alert in versions.alerts { outbox[alert.skillKey] = alert }
            pendingVersions = enabled ? outbox : [:]
            guard enabled else { pending = [:]; return }
            pending = pending.filter { key, _ in
                savedKeys.contains(key) && (seen[key]?.values.contains { ["warn", "fail"].contains($0) } ?? false)
            }
            // If delivery was pending and the provider now reports a different risk,
            // send the latest known warning, not the obsolete message.
            for key in Array(pending.keys) {
                if board.safetyNotice(for: key) != nil || board.skills.first(where: { $0.key == key })?.audit?.results.isEmpty == false {
                    let current = SavedWatch.check(board: board, savedKeys: [key], seen: [key: [:]])
                    pending[key] = current.alerts.first
                }
            }
            for alert in result.alerts { pending[alert.skillKey] = alert }
        }

        mutating func delivered(_ alert: Alert) {
            if pending[alert.skillKey] == alert { pending[alert.skillKey] = nil }
        }

        mutating func deliveredVersion(_ alert: Alert) {
            if pendingVersions?[alert.skillKey] == alert { pendingVersions?[alert.skillKey] = nil }
        }
    }

    private static func loadState() -> DeliveryState {
        if let data = UserDefaults.standard.data(forKey: stateKey),
           let state = try? JSONDecoder().decode(DeliveryState.self, from: data) { return state }
        return DeliveryState(seen: seen)
    }

    private static func persist(_ state: DeliveryState) -> Bool {
        do {
            UserDefaults.standard.set(try JSONEncoder().encode(state), forKey: stateKey)
            return true
        } catch {
            logger.error("Could not persist safety outbox: \(error.localizedDescription, privacy: .private)")
            return false
        }
    }

    /// Serialize foreground, iCloud and background delivery (MainActor is reentrant at await).
    @MainActor
    static func run(board: Board, savedKeys: [String]) async {
        let predecessor = deliveryTask
        let id = UUID()
        deliveryID = id
        let task = Task { @MainActor in
            await predecessor?.value
            await process(board: board, savedKeys: watchedKeys(savedKeys))
        }
        deliveryTask = task
        await task.value
        if deliveryID == id { deliveryTask = nil }
    }

    @MainActor
    private static func process(board: Board, savedKeys: [String]) async {
        let defaults = UserDefaults.standard
        let previous = BoardRevision(day: defaults.string(forKey: lastBoardDateKey) ?? "",
                                     generatedAt: defaults.string(forKey: lastGeneratedAtKey) ?? "")
        guard BoardRevision.accepts(day: board.date, generatedAt: board.generatedAt, over: previous) else { return }
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        var allowed = status == .authorized || status == .provisional
        #if os(iOS)
        allowed = allowed || status == .ephemeral
        #endif
        var state = loadState()
        state.observe(board: board, savedKeys: savedKeys, enabled: isEnabled && allowed)
        guard persist(state) else { return }
        defaults.set(board.date, forKey: lastBoardDateKey)
        defaults.set(board.generatedAt, forKey: lastGeneratedAtKey)
        for alert in state.pending.values.sorted(by: { $0.skillKey < $1.skillKey }) {
            guard isEnabled else {
                state.pending = [:]
                _ = persist(state)
                return
            }
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = .default
            content.userInfo = ["skillKey": alert.skillKey]
            let id = "skillrank.saved-watch.\(alert.skillKey).\(alert.boardDate)"
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
                state.delivered(alert)
                _ = persist(state)
            } catch {
                // Outbox remains durable; the next active/background refresh retries.
                logger.error("Safety alert scheduling failed: \(error.localizedDescription, privacy: .private)")
            }
        }
        for alert in (state.pendingVersions ?? [:]).values.sorted(by: { $0.skillKey < $1.skillKey }) {
            guard isEnabled else { return }
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = .default
            content.userInfo = ["skillKey": alert.skillKey]
            let id = "skillrank.saved-version.\(alert.skillKey).\(alert.boardDate)"
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
                state.deliveredVersion(alert)
                _ = persist(state)
            } catch {
                logger.error("Version alert scheduling failed: \(error.localizedDescription, privacy: .private)")
            }
        }
    }
}
