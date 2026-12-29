import Foundation

// Hình dạng latest.json mà bộ gom (src/board.ts) lưu lên Vercel Blob mỗi sáng.
// Mọi số trên màn lấy thẳng từ đây, không ước tính hay tự đặt.

// Đọc "dễ tính": trường lạ thì bỏ qua, trường thiếu hoặc sai kiểu thì lấy giá trị mặc định,
// một skill hỏng thì bỏ riêng skill đó. Nhờ vậy bộ gom thêm hoặc đổi một trường không làm
// mọi app đã cài đứng ở bảng cũ. Chỉ ngày và danh sách skill là bắt buộc.
// Mặc định luôn nghiêng về phía an toàn: không rõ đã kiểm an toàn thì coi là chưa kiểm.

struct Board: Codable, Equatable {
    let date: String
    let generatedAt: String
    let firstDay: Bool
    let comparedTo: String?
    let skills: [BoardSkill]
    let missing: [MissingSource]
    let safety: SafetyStats?
    /// Cảnh báo thật từ bộ gom, độc lập với danh sách skill đang xếp hạng.
    let safetyNotices: [SafetyNotice]

    init(date: String, generatedAt: String, firstDay: Bool, comparedTo: String?, skills: [BoardSkill],
         missing: [MissingSource], safety: SafetyStats?, safetyNotices: [SafetyNotice] = []) {
        self.date = date; self.generatedAt = generatedAt; self.firstDay = firstDay; self.comparedTo = comparedTo
        self.skills = skills; self.missing = missing; self.safety = safety; self.safetyNotices = safetyNotices
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decode(String.self, forKey: .date)
        skills = try c.decode(Lossy<BoardSkill>.self, forKey: .skills).items
        generatedAt = c.value(.generatedAt, default: "")
        firstDay = c.value(.firstDay, default: false)
        comparedTo = c.value(.comparedTo, default: nil)
        missing = (try? c.decode(Lossy<MissingSource>.self, forKey: .missing).items) ?? []
        safety = c.value(.safety, default: nil)
        safetyNotices = (try? c.decode(Lossy<SafetyNotice>.self, forKey: .safetyNotices).items) ?? []
    }

    var revision: BoardRevision? { BoardRevision(day: date, generatedAt: generatedAt) }

    func safetyNotice(for key: String) -> SafetyNotice? {
        safetyNotices.first { $0.key == key && !$0.riskyResults.isEmpty }
    }
}

struct SafetyNotice: Codable, Equatable {
    let key: String
    let name: String
    let skillsShId: String
    let observedAt: String
    let audit: SkillAudit

    var riskyResults: [AuditResult] {
        audit.results.filter { ["warn", "fail"].contains($0.status.lowercased()) }
    }
}

struct MissingSource: Codable, Equatable {
    let source: String
    let error: String

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        source = try c.decode(String.self, forKey: .source)
        error = c.value(.error, default: "")
    }
}

/// Mảng đọc từng phần tử; phần tử hỏng thì bỏ, không làm hỏng cả mảng.
struct Lossy<Element: Decodable>: Decodable {
    let items: [Element]

    init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        var out: [Element] = []
        while !c.isAtEnd {
            if let v = try? c.decode(Element.self) { out.append(v) } else { _ = try? c.decode(Skip.self) }
        }
        items = out
    }

    private struct Skip: Decodable {}
}

extension KeyedDecodingContainer {
    /// Thiếu trường hoặc sai kiểu thì lấy giá trị mặc định.
    func value<T: Decodable>(_ key: Key, default fallback: T) -> T {
        ((try? decodeIfPresent(T.self, forKey: key)) ?? nil) ?? fallback
    }
}

struct SafetyStats: Codable, Equatable {
    let considered: Int
    let keptChecked: Int
    let keptUnchecked: Int
    let droppedFlagged: Int
    let droppedPattern: Int
    let auditErrors: Int
}

struct BoardSkill: Codable, Equatable, Identifiable {
    let rank: Int
    let key: String
    let name: String
    let repo: String?
    let url: String
    let description: String?
    let fields: [String]
    let gain: Double
    let gainBasis: String
    let installs: Int?
    let stars: Int?
    let prs7d: Int
    let prDays7d: Int
    let discussion: Double
    let sources: [String]
    let score: Double
    let rankChange: Int?
    let safety: String
    let isNew: Bool
    /// Tối đa 3 bài thảo luận đầu (bộ gom cắt bớt); mentionCount là tổng số bài khi bộ gom có ghi.
    let mentions: [BoardMention]?
    let mentionCount: Int?
    /// SKILL.md thật trong kho (bộ gom đếm). Không có khi bộ gom chưa đo hoặc không tìm ra file.
    let size: SkillSize?
    /// Kết quả từng bên kiểm an toàn của skills.sh, đúng như bộ gom chép về. Không có khi bộ gom không hỏi được.
    let audit: SkillAudit?

    var id: String { key }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        key = try c.decode(String.self, forKey: .key)
        name = try c.decode(String.self, forKey: .name)
        rank = c.value(.rank, default: 0)
        repo = c.value(.repo, default: nil)
        url = c.value(.url, default: "")
        description = c.value(.description, default: nil)
        fields = c.value(.fields, default: [])
        gain = c.value(.gain, default: 0)
        gainBasis = c.value(.gainBasis, default: "none")
        installs = c.value(.installs, default: nil)
        stars = c.value(.stars, default: nil)
        prs7d = c.value(.prs7d, default: 0)
        prDays7d = c.value(.prDays7d, default: 0)
        discussion = c.value(.discussion, default: 0)
        sources = c.value(.sources, default: [])
        score = c.value(.score, default: 0)
        rankChange = c.value(.rankChange, default: nil)
        safety = c.value(.safety, default: "unchecked")
        isNew = c.value(.isNew, default: false)
        mentions = (try? c.decodeIfPresent(Lossy<BoardMention>.self, forKey: .mentions))?.map(\.items)
        mentionCount = c.value(.mentionCount, default: nil)
        size = c.value(.size, default: nil)
        audit = c.value(.audit, default: nil)
    }

    var isUnchecked: Bool { safety != "checked" }

    /// Có bên kiểm ghi "fail": Today ẩn skill này.
    var hasFailedAudit: Bool { audit?.results.contains { $0.status.lowercased() == "fail" } ?? false }

    /// Chưa có số hôm qua để so, nên chưa có mức tăng.
    var hasNoGrowthYet: Bool { gainBasis == "none" || rankChange == nil }

    var publisher: String? { repo?.split(separator: "/").first.map(String.init) }
}

/// audited: có ít nhất một bên kiểm. not-audited: skills.sh chưa có kết quả nào (trả 404).
struct SkillAudit: Codable, Equatable {
    let state: String
    let results: [AuditResult]

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        state = c.value(.state, default: "not-audited")
        results = (try? c.decodeIfPresent(Lossy<AuditResult>.self, forKey: .results))?.map(\.items) ?? []
    }
}

/// Một bên kiểm (Gen Agent Trust Hub, Socket, Snyk, Runlayer, ZeroLeaks): pass, warn hoặc fail.
struct AuditResult: Codable, Equatable {
    let provider: String
    let status: String
    let summary: String?
    let auditedAt: String?
    let riskLevel: String?
}

struct BoardMention: Codable, Equatable {
    let source: String
    let url: String
    let title: String
}

struct SkillSize: Codable, Equatable {
    let path: String
    let words: Int
    let bytes: Int
}

enum SkillField: String, CaseIterable, Identifiable {
    case design = "Design"
    case engineering = "Engineering"
    case product = "Product"
    case data = "Data"
    case writing = "Writing"

    var id: String { rawValue }
}

/// Tên hiện trên màn cho từng nguồn của bộ gom (SourceId trong src/types.ts).
enum SourceInfo {
    static let displayName: [String: String] = [
        "skills.sh": "skills.sh",
        "github": "GitHub",
        "anthropic": "Anthropic",
        "awesome-list": "Awesome list",
        "hackernews": "Hacker News",
        "stackoverflow": "Stack Overflow",
        "skillsmp": "SkillsMP",
        "claude-skills-hub": "Skills Hub",
        "claude-marketplaces": "Marketplaces",
        "aiuxplayground": "AI UX Playground",
    ]

    /// Chỉ hai nguồn có logo: GitHub (được dùng khi báo có lấy dữ liệu từ GitHub, giữ nguyên hình, chỉ trắng hoặc đen)
    /// và Awesome list. skills.sh (Vercel), Hacker News (Y Combinator), Stack Overflow (Stack Exchange) cần xin phép
    /// bằng văn bản mới được dùng logo, nên chỉ ghi tên đầy đủ (Vu 24/12: chữ viết tắt người dùng không hiểu).
    static let logo: [String: String] = [
        "github": "Logo-GitHub",
        "awesome-list": "Logo-AwesomeList",
    ]

    /// Thứ tự ưu tiên khi chỉ hiện 2 nguồn: nguồn có lượt cài trước, rồi GitHub.
    static let priority = ["skills.sh", "github", "anthropic", "awesome-list", "hackernews",
                           "stackoverflow", "skillsmp", "claude-skills-hub", "claude-marketplaces", "aiuxplayground"]

    /// Bộ gom đọc 10 nguồn (thêm AI UX Playground 25/12) (README của kho, bước A2).
    static let totalSources = 10

    static func ordered(_ sources: [String]) -> [String] {
        sources.sorted { (priority.firstIndex(of: $0) ?? 99) < (priority.firstIndex(of: $1) ?? 99) }
    }
}

/// history.json của bộ gom: hạng và điểm mỗi ngày (30 ngày) của skill trên bảng hôm nay,
/// lấy đúng từ các bảng đã lưu. Ngày skill không có trên bảng thì không có số.
struct BoardHistory: Codable, Equatable {
    let date: String
    let days: [String]
    let skills: [String: [String: HistoryPoint]]

    init(date: String, days: [String], skills: [String: [String: HistoryPoint]]) {
        self.date = date; self.days = days; self.skills = skills
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decode(String.self, forKey: .date)
        days = c.value(.days, default: [])
        // Từng skill, từng ngày đọc riêng: một điểm hỏng không làm mất cả biểu đồ.
        let raw = (try? c.decode([String: [String: LossyPoint]].self, forKey: .skills)) ?? [:]
        skills = raw.mapValues { $0.compactMapValues(\.point) }
    }

    private struct LossyPoint: Decodable {
        let point: HistoryPoint?
        init(from decoder: Decoder) throws { point = try? HistoryPoint(from: decoder) }
    }

    struct HistoryPoint: Codable, Equatable {
        let rank: Int
        let score: Double
    }
}


// App-owned UI translations. Repository and provider identifiers/data remain unchanged.
enum L10n {
    static let key = "appLanguage"

    static func resolved(_ choice: String? = UserDefaults.standard.string(forKey: key),
                         preferred: [String] = Locale.preferredLanguages) -> String {
        if let choice, choice == "vi" || choice == "en" { return choice }
        for language in preferred {
            let base = language.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first
            if base == "vi" { return "vi" }
            if base == "en" { return "en" }
        }
        return "en"
    }

    static var locale: Locale { Locale(identifier: resolved() == "vi" ? "vi_VN" : "en_US") }

    static func choose(_ english: String, _ vietnamese: String) -> String {
        resolved() == "vi" ? vietnamese : english
    }

    static func t(_ key: String, language: String = resolved()) -> String {
        language == "vi" ? (translations[key] ?? key) : key
    }

    private static let translations: [String: String] = [
        "Today": "Hôm nay",
        "Saved": "Đã lưu",
        "Settings": "Cài đặt",
        "Compare": "So sánh",
        "Welcome": "Chào mừng",
        "Fields": "Lĩnh vực",
        "Design": "Thiết kế",
        "Engineering": "Kỹ thuật",
        "Product": "Sản phẩm",
        "Data": "Dữ liệu",
        "Writing": "Viết lách",
        "All": "Tất cả",
        "For you": "Dành cho bạn",
        "Save": "Lưu",
        "Undo": "Hoàn tác",
        "Done": "Xong",
        "Cancel": "Hủy",
        "Share": "Chia sẻ",
        "Copy": "Sao chép",
        "Copied": "Đã sao chép",
        "Continue": "Tiếp tục",
        "Skip": "Bỏ qua",
        "Get Started": "Bắt đầu",
        "Not Now": "Để sau",
        "Not now": "Để sau",
        "Turn On": "Bật",
        "Turn On Notifications": "Bật thông báo",
        "On": "Bật",
        "Off": "Tắt",
        "New": "Mới",
        "Next": "Tiếp",
        "Got it": "Đã hiểu",
        "Search skills": "Tìm skill",
        "Search saved skills": "Tìm skill đã lưu",
        "Clear search": "Xóa tìm kiếm",
        "YOUR FIELDS": "LĨNH VỰC CỦA BẠN",
        "NOTIFICATIONS": "THÔNG BÁO",
        "Preferred alert time": "Giờ nhận thông báo",
        "Safety alerts for saved skills": "Cảnh báo an toàn cho skill đã lưu",
        "Notifications": "Thông báo",
        "APPEARANCE": "GIAO DIỆN",
        "Appearance": "Giao diện",
        "System": "Theo hệ thống",
        "Light": "Sáng",
        "Dark": "Tối",
        "Choose how SkillRank looks.": "Chọn giao diện của SkillRank.",
        "ABOUT": "GIỚI THIỆU",
        "Privacy Policy": "Chính sách quyền riêng tư",
        "Support": "Hỗ trợ",
        "Read how SkillRank handles data or get help.": "Tìm hiểu cách SkillRank xử lý dữ liệu hoặc nhận hỗ trợ.",
        "\" For you\"": "Dành cho bạn",
        "STEP 1 OF 2": "BƯỚC 1/2",
        "STEP 2 OF 2": "BƯỚC 2/2",
        "What do you work on?": "Bạn làm việc trong lĩnh vực nào?",
        "“̀For you” on Today puts these fields first. You can switch to All any time.": "Mục Dành cho bạn ưu tiên những lĩnh vực này. Bạn có thể chọn Tất cả bất cứ lúc nào.",
        "“For you” on Today puts these fields first. You can switch to All any time.": "Mục Dành cho bạn ưu tiên những lĩnh vực này. Bạn có thể chọn Tất cả bất cứ lúc nào.",
        "Pick as many as you like.": "Chọn số lượng tùy bạn.",
        "Choose a notification time": "Chọn giờ nhận thông báo",
        "Notify me at": "Thông báo lúc",
        "New skill in the Top 10": "Skill mới vào Top 10",
        "Open SkillRank to see the latest ranking.": "Mở SkillRank để xem bảng xếp hạng mới nhất.",
        "When the board comes out": "Khi bảng được cập nhật",
        "Custom time": "Giờ tùy chọn",
        "Custom alert time": "Giờ thông báo tùy chọn",
        "You can change this later in Settings.": "Bạn có thể đổi giờ trong Cài đặt.",
        "Preview of today’s board": "Xem trước bảng hôm nay",
        "Example notification: New skill in the Top 10. Open SkillRank to see the latest ranking.": "Thông báo mẫu: Skill mới vào Top 10. Mở SkillRank để xem bảng xếp hạng mới nhất.",
        "Discover trending agent skills every day in the fields you choose. See why each one is popular, how much room it takes up in Claude, and copy a prompt for Claude or Codex.": "Khám phá skill AI agent thịnh hành mỗi ngày theo lĩnh vực bạn chọn. Tìm hiểu lý do skill nổi bật, độ dài khi nạp vào Claude và sao chép prompt cho Claude hoặc Codex.",
        "Get an alert when a new skill enters the global Top 10. Delivery depends on iOS background refresh. Safety alerts for saved skills are optional in Settings.": "Nhận thông báo khi skill mới vào Top 10 toàn cầu. Thời điểm nhận phụ thuộc vào làm mới nền của iOS. Có thể bật hoặc tắt cảnh báo an toàn trong Cài đặt.",
        "Safety alerts report Warn or Fail found during daily checks of recently ranked skills. They aren't continuous monitoring, and delivery depends on iOS. Manage notification permission in iPhone Settings.": "Cảnh báo báo kết quả Warn hoặc Fail trong lần kiểm tra hằng ngày. Đây không phải giám sát liên tục; thời điểm nhận phụ thuộc iOS. Quản lý quyền thông báo trong Cài đặt iPhone.",
        "Explains how the hot score works": "Giải thích cách tính điểm xu hướng",
        "Refreshing…": "Đang cập nhật…",
        "Try Again": "Thử lại",
        "No skills on today’s board match.": "Không có skill phù hợp trong bảng hôm nay.",
        "Nothing in this field today": "Hôm nay chưa có skill trong lĩnh vực này",
        "Switch to All to see the whole board.": "Chọn Tất cả để xem bảng đầy đủ.",
        "Opens the skill’s details": "Mở chi tiết skill",
        "Loading today’s board": "Đang tải bảng hôm nay",
        "Loading today’s board…": "Đang tải bảng hôm nay…",
        "Can’t load today’s board": "Không tải được bảng hôm nay",
        "Connect to the internet and try again. Your saved skills are still on the Saved tab.": "Kết nối mạng và thử lại. Các skill đã lưu vẫn có trong mục Đã lưu.",
        "No board on this phone yet.": "Chưa có bảng trên thiết bị này.",
        " · Ranked by hot score": " · Xếp theo điểm xu hướng",
        "Save skills to compare them later": "Lưu skill để so sánh sau",
        "Tap Save at the bottom of any skill. Saved skills stay on this phone, even offline.": "Chạm Lưu ở cuối trang skill. Skill đã lưu vẫn có trên máy, kể cả khi ngoại tuyến.",
        "No saved skills match.": "Không có skill đã lưu phù hợp.",
        "Remove from Saved": "Xóa khỏi Đã lưu",
        "Dismiss undo": "Đóng hoàn tác",
        "Nothing saved yet": "Chưa lưu skill nào",
        "Not on the latest board · Current safety status unknown": "Không có trong bảng mới nhất · Chưa rõ trạng thái an toàn hiện tại",
        "Not on today’s board": "Không có trong bảng hôm nay",
        "Install growth today": "Tăng lượt cài hôm nay",
        "Total installs": "Tổng lượt cài",
        "Listed in sources": "Xuất hiện ở các nguồn",
        "Places moved up": "Số hạng tăng",
        "Length when loaded": "Độ dài khi nạp",
        "GitHub stars": "Sao GitHub",
        "Pull requests, last 7 days": "Pull request trong 7 ngày",
        "HEAD TO HEAD": "SO SÁNH TRỰC TIẾP",
        "HOT SCORE PER DAY": "ĐIỂM XU HƯỚNG THEO NGÀY",
        "Compare the Two": "So sánh hai skill",
        "Before you install": "Trước khi cài",
        "How it works": "Cách hoạt động",
        "Install · Claude or Codex": "Cài đặt · Claude hoặc Codex",
        "Remove · Claude or Codex": "Gỡ bỏ · Claude hoặc Codex",
        "SkillRank never installs anything. You paste the prompt into Claude or Codex.": "SkillRank không tự cài đặt. Bạn dán prompt vào Claude hoặc Codex.",
        "Why it’s hot": "Vì sao thịnh hành",
        "Scores before Dec 23 used an older formula, so they are left out.": "Điểm trước 23/12 dùng công thức cũ nên không hiển thị.",
        "Last 30 days": "30 ngày gần nhất",
        "Not enough data": "Chưa đủ dữ liệu",
        "No growth since yesterday": "Không tăng so với hôm qua",
        "Copied — paste prompt": "Đã sao chép — dán prompt",
        "Copy Install Prompt": "Sao chép prompt cài đặt",
        "Copied. Paste it into Claude or Codex.": "Đã sao chép. Dán vào Claude hoặc Codex.",
        "A safety check reported Warn or Fail. The install prompt is unavailable. Review the latest check before use.": "Kiểm tra an toàn báo Warn hoặc Fail. Prompt cài đặt không khả dụng. Xem kết quả kiểm tra mới nhất trước khi dùng.",
        "Not fully safety-checked. SkillRank has no current result showing all three required checks passed.": "Chưa được kiểm tra an toàn đầy đủ. Chưa có kết quả hiện tại xác nhận cả ba kiểm tra đều đạt.",
        "No growth, discussion or pull requests yet.": "Chưa có tăng trưởng, thảo luận hoặc pull request.",
        "talked about online": "được thảo luận trực tuyến",
        "all of the last 7 days": "cả 7 ngày vừa qua",
        ", with ": ", và ",
        " Install growth counts once there is an earlier day to compare.": " Tăng lượt cài được tính khi có ngày trước để đối chiếu.",
        "SAFETY CHECKS · SKILLS.SH": "KIỂM TRA AN TOÀN · SKILLS.SH",
        "Not checked yet": "Chưa kiểm tra",
        "Pass": "Đạt",
        "Warn": "Cảnh báo",
        "Fail": "Không đạt",
        "Hot score per day": "Điểm xu hướng theo ngày",
        "Gaps indicate days with no available score.": "Khoảng trống là ngày không có dữ liệu điểm.",
        "30d ago": "30 ngày trước",
        "Top today": "Đứng đầu hôm nay",
        "Not safety-checked": "Chưa kiểm tra an toàn",
        "Notifications are off": "Thông báo đang tắt",
        "Install growth": "Tăng lượt cài",
        "Talked about": "Mức độ thảo luận",
        "Kept up to date": "Cập nhật gần đây",
        "Listed in many places": "Xuất hiện nhiều nơi",
        "No data yet": "Chưa có dữ liệu",
        "new stars": "sao mới",
        "new installs": "lượt cài mới",
        "3+ posts today": "3+ bài viết hôm nay",
        "Posts today": "Bài viết hôm nay",
        "HOW THE SCORE ADDS UP": "CÁC THÀNH PHẦN ĐIỂM",
        "Biggest": "Nhiều nhất",
        "Half as much": "Bằng một nửa",
        "Up to +1": "Tối đa +1",
        "+0.25 each": "+0,25 mỗi nguồn",
        "New installs on skills.sh since the day before. This part counts the most.": "Lượt cài mới trên skills.sh từ hôm trước. Thành phần này có trọng số lớn nhất.",
        "Posts on Hacker News and Stack Overflow in the last 24 hours, with more for upvotes and comments.": "Bài đăng trên Hacker News và Stack Overflow trong 24 giờ, tính thêm lượt bình chọn và bình luận.",
        "How many of the last 7 days the skill’s code got changes. 7 of 7 days adds 1.": "Số ngày mã nguồn thay đổi trong 7 ngày gần nhất. Đủ 7 ngày cộng 1 điểm.",
        "How many of 10 skill lists include it. Each list after the first adds 0.25.": "Số danh sách trong 10 nguồn có skill này. Mỗi nguồn sau nguồn đầu cộng 0,25 điểm.",
        "Very large install and post counts are scaled down, so one huge skill can’t take over the board.": "Số lượt cài và bài đăng rất lớn được điều chỉnh để một skill không chiếm toàn bộ bảng.",
        "A source that fails that morning adds nothing. SkillRank never guesses a number.": "Nguồn bị lỗi vào buổi sáng không cộng điểm. SkillRank không bịa số liệu.",
        "Open any skill to see exactly how its score adds up.": "Mở skill để xem các thành phần điểm cụ thể.",
        "How the hot score works": "Cách tính điểm xu hướng",
        "Updated every morning at 7:00 from public sources": "Cập nhật mỗi sáng 7:00 từ nguồn công khai",
        "The hot score shows which skills people are picking up right now. Each morning SkillRank adds up 4 parts, all counted from public sources. A higher score means more is happening around the skill today.": "Điểm xu hướng cho biết skill nào đang được quan tâm. Mỗi sáng SkillRank cộng 4 thành phần từ nguồn công khai. Điểm cao hơn cho thấy skill đang có nhiều hoạt động hơn hôm nay.",
        "THE 4 PARTS": "4 THÀNH PHẦN",
        "skills.sh hasn’t run its security checks on this skill yet. Read what it does before you install it.": "skills.sh chưa chạy kiểm tra bảo mật cho skill này. Đọc cách hoạt động trước khi cài.",
        "Hot score": "Điểm xu hướng",
        "1 OF 2": "1/2",
        "2 OF 2": "2/2",
        "New on the board today": "Mới xuất hiện hôm nay",
        "Same place as yesterday": "Giữ nguyên hạng so với hôm qua",
        "HOT SCORE": "ĐIỂM XU HƯỚNG",
    ]
}
