import Foundation
import Observation

/// Tải bảng mới nhất của bộ gom và giữ bản gần nhất trong máy để xem khi mất mạng.
@MainActor
@Observable
final class BoardStore {
    enum Phase: Equatable {
        case loading
        case loaded
        /// Không tải được và trong máy chưa có bảng nào.
        case failedNothingSaved
    }

    /// Mã skill người dùng chạm trên widget (skillrank://skill/<key>); Today mở trang chi tiết rồi xoá.
    var pendingSkillKey: String?

    /// Lĩnh vực người dùng chạm ở tab Fields; Today lọc theo nó rồi xoá.
    var pendingFieldFilter: FieldFilter?

    /// latest.json công khai trên Vercel Blob của dự án skill-rank.
    nonisolated static let latestURL = URL(constant: "https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/latest.json")
    /// history.json cùng kho, bộ gom đăng mỗi sáng cùng với bảng.
    nonisolated static let historyURL = URL(constant: "https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/history.json")

    private(set) var board: Board?
    private(set) var phase: Phase = .loading
    /// true khi đang hiện bảng lưu trong máy vì không tải được bảng mới.
    private(set) var isOffline = false
    private(set) var savedAt: Date?

    /// Điểm theo ngày của các bảng máy này đã tải. Chỉ dùng khi chưa có history.json của bộ gom.
    let history: ScoreHistory
    /// Tệp lịch sử của bộ gom, giữ bản gần nhất trong máy.
    private(set) var published: BoardHistory?

    private let session: URLSession
    private let cacheURL: URL
    private let historyCacheURL: URL
    private let metaURL: URL
    /// Dấu phiên bản máy chủ gửi kèm mỗi tệp, để lần sau chỉ hỏi "có bản mới chưa".
    private var meta = FetchMeta()
    private var historyTask: Task<Void, Never>?
    private var historyGeneration = UUID()
    private var refreshing = false

    struct FetchMeta: Codable {
        var boardETag: String?
        var boardLastModified: String?
        var boardCheckedAt: Date?
        var historyETag: String?
        var historyLastModified: String?
        /// Máy chủ báo quá tải (429): trước giờ này khỏi hỏi lại, trừ khi người dùng kéo để tải lại.
        var retryNotBefore: Date?
    }

    /// Đọc Retry-After (số giây, hoặc một mốc giờ HTTP). Không có thì chờ 5 phút.
    static func retryDate(from header: String?, now: Date = Date()) -> Date {
        if let header {
            if let seconds = TimeInterval(header.trimmingCharacters(in: .whitespaces)), seconds >= 0 {
                return now.addingTimeInterval(min(seconds, 6 * 3600))
            }
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = .gmt
            f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
            if let date = f.date(from: header), date > now { return min(date, now.addingTimeInterval(6 * 3600)) }
        }
        return now.addingTimeInterval(300)
    }

    /// All screenshot arguments are inert in Release, including live-data smoke tests.
    static func captureFlag(_ flag: String, arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        #if DEBUG
        return arguments.contains(flag)
        #else
        return false
        #endif
    }

    #if DEBUG
    /// Deterministic data for XCTest only. The normal app never uses these values.
    static var uiTestMode: String? { ProcessInfo.processInfo.environment["SKILLRANK_UI_TEST"] }
    static func uiFixture() -> Board {
        let json = """
        {"date":"2026-12-26","generatedAt":"2026-12-26T00:10:00Z","skills":[
          {"key":"qa/demo/alpha","name":"qa-alpha","rank":1,"score":2.5,"repo":"qa/demo","url":"https://example.invalid/alpha","description":"Design accessibility interface testing and contrast","fields":["Design"],"safety":"checked","audit":{"state":"audited","results":[{"provider":"Fixture","status":"pass"}]},"gain":42,"gainBasis":"installs","installs":1000,"stars":50,"rankChange":1,"sources":["github"],"size":{"path":"skills/qa-alpha/SKILL.md","words":1200,"bytes":8000},"skillFile":{"compatibility":null,"license":"Complete terms in LICENSE.txt","allowedTools":[],"shellCommands":0,"scriptFiles":0},"scans":{"state":"audited","results":[{"provider":"Gen Agent Trust Hub","status":"pass","auditedAt":"2026-12-25T05:00:00Z"},{"provider":"Socket","status":"pass","auditedAt":"2026-12-25T05:00:00Z"},{"provider":"Snyk","status":"pass","auditedAt":"2026-12-26T05:00:00Z"}],"sourceUrl":"https://example.invalid/scans/alpha"},"maintenance":{"status":"known","path":"skills/qa-alpha","lastCommit":"2026-12-20T10:00:00Z","commits90d":4,"commits90dMore":false,"checkedAt":"2026-12-26T00:10:00Z"},"signals":{"checked":["terminal","network","secrets","writes-outside","obfuscated","ignore-rules"],"counts":{"terminal":1},"hits":[{"kind":"terminal","file":"skills/qa-alpha/SKILL.md","line":12,"quote":"run `npx prettier --write` on changed files"}],"files":["skills/qa-alpha/SKILL.md"]},"skillMd":{"fingerprint":"sha256:alpha2","firstSeen":"2026-12-24","path":"skills/qa-alpha/SKILL.md"},"versions":[{"fingerprint":"sha256:alpha2","firstSeen":"2026-12-24","path":"skills/qa-alpha/SKILL.md","signalCounts":{"terminal":1},"allowedTools":["Bash"]},{"fingerprint":"sha256:alpha1","firstSeen":"2026-12-20","path":"skills/qa-alpha/SKILL.md","signalCounts":{},"allowedTools":[]}]},
          {"key":"qa/demo/beta","name":"qa-beta","rank":2,"score":1.1,"repo":"qa/demo","url":"https://example.invalid/beta","description":"Design accessibility interface testing and contrast","fields":["Design"],"safety":"checked","audit":{"state":"audited","results":[{"provider":"Fixture","status":"pass"}]},"gain":20,"gainBasis":"installs","installs":500,"stars":30,"rankChange":2,"sources":["github"],"size":{"path":"skills/qa-beta/SKILL.md","words":640,"bytes":4100},"skillFile":{"compatibility":"Claude Code and Codex","license":"MIT","allowedTools":["Bash","Read"],"shellCommands":3,"scriptFiles":1},"github":{"forks":12,"license":"MIT","lastCommit":"2026-12-20T10:00:00Z","contributors":3},"maintenance":{"status":"unknown","reason":"GitHub commit history could not be read","checkedAt":"2026-12-26T00:10:00Z"}},
          {"key":"qa/demo/gamma","name":"qa-gamma","rank":3,"score":0.8,"repo":"qa/demo","description":"Engineering code review testing","fields":["Engineering"],"safety":"unchecked"},
          {"key":"qa/demo/delta","name":"qa-delta","rank":4,"score":0.6,"repo":"qa/demo","description":"Video caption rendering","fields":[],"safety":"unchecked"}
        ]}
        """
        // Bảng mẫu chỉ cho XCTest (DEBUG): đủ các trạng thái bằng chứng, có, không rõ, chưa đọc. Không bao giờ hiện cho người dùng.
        let fixture = try! JSONDecoder().decode(Board.self, from: Data(json.utf8))
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")
        f.dateFormat = "yyyy-MM-dd"
        var skills = fixture.skills
        if ProcessInfo.processInfo.environment["SKILLRANK_UI_EXPANDED"] == "yes" {
            let extra = (4...12).map { rank in
                """
                {"key":"qa/demo/extra-\(rank)","name":"qa-extra-\(rank)","rank":\(rank),"score":0.5,"fields":["Design"],"safety":"unchecked"}
                """
            }.joined(separator: ",")
            if let more = try? JSONDecoder().decode([BoardSkill].self, from: Data("[\(extra)]".utf8)) { skills += more }
        }
        return Board(date: f.string(from: Date()), generatedAt: ISO8601DateFormatter().string(from: Date()),
                     firstDay: false, comparedTo: nil, skills: skills, missing: [], safety: nil)
    }

    /// Hạng theo ngày cho XCTest: qa-alpha có 5 ngày trên bảng, hôm nay khớp đúng hạng và điểm của bảng mẫu.
    static func uiHistoryFixture(for board: Board) -> BoardHistory {
        let dates = ScoreHistory.dates(endingAt: board.date)
        var alpha: [String: BoardHistory.HistoryPoint] = [:]
        for (offset, rank) in [3, 2, 2, 1].enumerated() where dates.count > 5 {
            alpha[dates[dates.count - 5 + offset]] = .init(rank: rank, score: 2.0)
        }
        if let today = board.skills.first(where: { $0.key == "qa/demo/alpha" }) {
            alpha[board.date] = .init(rank: today.rank, score: today.score)
        }
        return BoardHistory(date: board.date, days: dates, skills: ["qa/demo/alpha": alpha])
    }
    #endif

    init(session: URLSession = .shared, cacheDirectory: URL? = nil, historyDirectory: URL? = nil) {
        self.session = session
        history = ScoreHistory(directory: historyDirectory)
        // Bảng để xem khi mất mạng nằm trong Application Support: iOS có thể tự xoá thư mục Caches khi máy đầy.
        let folder = cacheDirectory ?? Self.storageFolder()
        self.cacheURL = folder.appendingPathComponent("latest-board.json")
        self.historyCacheURL = folder.appendingPathComponent("history.json")
        self.metaURL = folder.appendingPathComponent("fetch-meta.json")
        #if DEBUG
        if let mode = Self.uiTestMode {
            if mode == "loading" { phase = .loading }
            else if mode == "offline" { phase = .failedNothingSaved }
            else {
                let fixture = Self.uiFixture()
                board = fixture
                published = Self.uiHistoryFixture(for: fixture)
                phase = .loaded
                isOffline = mode == "cached"
            }
            return
        }
        #endif
        if let m = DataLog.read(FetchMeta.self, from: metaURL) {
            meta = m
        }
        published = DataLog.read(BoardHistory.self, from: historyCacheURL)
        if let saved = DataLog.read(Board.self, from: cacheURL) {
            board = saved
            history.record(saved)
            savedAt = meta.boardCheckedAt
            phase = .loaded
        }
    }

    /// Bộ gom chạy 7:00 giờ Việt Nam (0:00 UTC). Bảng đang có ra hôm nào thì bảng kế tiếp
    /// sớm nhất là 0:15 UTC hôm sau (chừa 15 phút cho bộ gom chạy). Trước giờ đó khỏi hỏi máy chủ.
    nonisolated static func nextBoardExpected(after generatedAt: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let made = f.date(from: generatedAt) ?? ISO8601DateFormatter().date(from: generatedAt)
        guard let made else { return nil }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let day = utc.startOfDay(for: made)
        return utc.date(byAdding: .minute, value: 24 * 60 + 15, to: day)
    }

    /// Một phản hồi HTTP 200/304 không chứng minh rằng bộ gom đã tạo bảng mới.
    nonisolated static func isBoardStale(generatedAt: String, now: Date = Date()) -> Bool {
        guard let expected = nextBoardExpected(after: generatedAt) else { return true }
        return now >= expected
    }

    var isStale: Bool {
        guard let board else { return false }
        return Self.isBoardStale(generatedAt: board.generatedAt)
    }

    /// Có nên hỏi máy chủ không. Chưa có bảng, vừa mất mạng, hay người dùng kéo để tải lại thì hỏi;
    /// còn lại chỉ hỏi khi đã tới giờ bảng mới có thể ra.
    nonisolated static func shouldAsk(force: Bool, generatedAt: String?, isOffline: Bool, now: Date) -> Bool {
        if force || isOffline { return true }
        guard let generatedAt, let next = nextBoardExpected(after: generatedAt) else { return true }
        return now >= next
    }

    /// Chờ máy chủ tối đa 15 giây; quá thì coi như mất mạng và hiện bảng trong máy.
    nonisolated static let requestTimeout: TimeInterval = 15

    /// Mở app hoặc quay lại app: hiện ngay bảng trong máy, chỉ hỏi máy chủ khi có thể đã có bảng mới.
    /// Kéo xuống để tải lại (force) thì luôn hỏi, nhưng vẫn là câu hỏi "có bản mới chưa".
    func refresh(force: Bool = false) async {
        #if DEBUG
        if Self.uiTestMode != nil {
            if force {
                board = Self.uiFixture()
                phase = .loaded
                isOffline = false
            }
            return
        }
        #endif
        // Mở app gọi tải hai lần cùng lúc (khi mở và khi app hiện lên): chỉ hỏi máy chủ một lần.
        guard !refreshing else { return }
        guard Self.shouldAsk(force: force, generatedAt: board?.generatedAt, isOffline: isOffline, now: Date()) else { return }
        if !force, let wait = meta.retryNotBefore, Date() < wait, board != nil { return }
        refreshing = true
        defer { refreshing = false }
        if board == nil { phase = .loading }
        do {
            var request = URLRequest(url: Self.latestURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.timeoutInterval = Self.requestTimeout
            if board != nil {
                if let etag = meta.boardETag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
                if let lm = meta.boardLastModified { request.setValue(lm, forHTTPHeaderField: "If-Modified-Since") }
            }
            let (data, response) = try await session.data(for: request)
            #if DEBUG
            Self.logRequest("latest", response, data.count, directory: cacheURL.deletingLastPathComponent())
            #endif
            let http = response as? HTTPURLResponse
            if http?.statusCode == 429 {
                meta.retryNotBefore = Self.retryDate(from: http?.value(forHTTPHeaderField: "Retry-After"))
                saveMeta()
                throw URLError(.badServerResponse)
            }
            meta.retryNotBefore = nil
            if http?.statusCode == 304, board != nil {
                // Máy chủ báo bảng chưa đổi: không tải lại gì.
                meta.boardCheckedAt = Date()
            } else {
                guard http?.statusCode == 200 else { throw URLError(.badServerResponse) }
                let fresh = try JSONDecoder().decode(Board.self, from: data)
                guard BoardRevision.accepts(day: fresh.date, generatedAt: fresh.generatedAt, over: board?.revision) else {
                    throw URLError(.cannotParseResponse)
                }
                let changedRevision = fresh.revision != board?.revision
                if changedRevision {
                    historyTask?.cancel()
                    historyTask = nil
                    historyGeneration = UUID()
                    // Same-day revisions can change today’s ranks/scores. Revalidate history.
                    published = nil
                    meta.historyETag = nil
                    meta.historyLastModified = nil
                }
                board = fresh
                history.record(fresh)
                DataLog.write(data, to: cacheURL)
                meta.boardETag = http?.value(forHTTPHeaderField: "ETag")
                meta.boardLastModified = http?.value(forHTTPHeaderField: "Last-Modified")
                meta.boardCheckedAt = Date()

            }
            savedAt = meta.boardCheckedAt
            saveMeta()
            isOffline = false
            phase = .loaded
        } catch {
            DataLog.logger.notice("Board refresh failed: \(String(describing: error), privacy: .public)")
            if board != nil {
                isOffline = true
                phase = .loaded
            } else {
                phase = .failedNothingSaved
            }
        }
    }

    /// Lịch sử của đúng ngày bảng đang hiện; khác ngày thì không dùng.
    var historyForBoard: BoardHistory? {
        guard let board, let published, Self.historyMatches(published, board: board) else { return nil }
        return published
    }

    /// The existing history feed has no generatedAt: require actual current-day points
    /// to match the board revision. Missing points remain gaps, never fabricated.
    static func historyMatches(_ history: BoardHistory, board: Board) -> Bool {
        guard history.date == board.date else { return false }
        return board.skills.allSatisfy { skill in
            guard let point = history.skills[skill.key]?[board.date] else { return true }
            return point.rank == skill.rank && point.score == skill.score
        }
    }

    /// Trang chi tiết gọi khi cần biểu đồ. Đã có lịch sử của ngày bảng đang hiện thì không tải nữa.
    func loadHistoryIfNeeded() async {
        #if DEBUG
        if Self.uiTestMode != nil { return }
        #endif
        guard board != nil, historyForBoard == nil else { return }
        if let historyTask { return await historyTask.value }
        let generation = historyGeneration
        let task = Task { await fetchHistory(generation: generation) }
        historyTask = task
        await task.value
    }

    private func fetchHistory(generation: UUID) async {
        defer { if historyGeneration == generation { historyTask = nil } }
        do {
            var request = URLRequest(url: Self.historyURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.timeoutInterval = Self.requestTimeout
            if published != nil {
                if let etag = meta.historyETag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
                if let lm = meta.historyLastModified { request.setValue(lm, forHTTPHeaderField: "If-Modified-Since") }
            }
            let (data, response) = try await session.data(for: request)
            #if DEBUG
            Self.logRequest("history", response, data.count, directory: cacheURL.deletingLastPathComponent())
            #endif
            guard !Task.isCancelled, historyGeneration == generation else { return }
            let http = response as? HTTPURLResponse
            guard http?.statusCode == 200 else { return }
            let fresh = try JSONDecoder().decode(BoardHistory.self, from: data)
            guard let board, Self.historyMatches(fresh, board: board) else { return }
            published = fresh
            DataLog.write(data, to: historyCacheURL)
            meta.historyETag = http?.value(forHTTPHeaderField: "ETag")
            meta.historyLastModified = http?.value(forHTTPHeaderField: "Last-Modified")
            saveMeta()
        } catch {
            // Chưa có tệp hoặc mất mạng: biểu đồ dùng bảng đã tải trong máy. Lần mở sau thử lại.
            // The generation-scoped defer releases only its own request.
        }
    }

    #if DEBUG
    /// Chỉ bản dựng thử: ghi mỗi lần app hỏi máy chủ, để máy Mac của GitHub đếm số lần tải mỗi lần mở app.
    static func logRequest(_ name: String, _ response: URLResponse?, _ bytes: Int, directory: URL) {
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        let line = "\(name) \(code) \(bytes)B\n"
        let url = directory.appendingPathComponent("request-log.txt")
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close() }
        else { try? Data(line.utf8).write(to: url) }
    }
    #endif

    /// Thư mục giữ bảng trong máy. Lần đầu chạy bản này thì chuyển các tệp cũ từ Caches sang.
    private static func storageFolder() -> URL {
        let fm = FileManager.default
        let caches = fm.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        guard var folder = try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                       appropriateFor: nil, create: true)
            .appendingPathComponent("Board", isDirectory: true) else { return caches }
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true  // tải lại được, không cần sao lưu lên iCloud
            try folder.setResourceValues(values)
        } catch {
            return caches
        }
        for name in ["latest-board.json", "history.json", "fetch-meta.json"] {
            let old = caches.appendingPathComponent(name)
            let new = folder.appendingPathComponent(name)
            if !fm.fileExists(atPath: new.path), fm.fileExists(atPath: old.path) {
                try? fm.moveItem(at: old, to: new)
            }
        }
        return folder
    }

    private func saveMeta() {
        if let data = try? JSONEncoder().encode(meta) { DataLog.write(data, to: metaURL) }
    }
}
