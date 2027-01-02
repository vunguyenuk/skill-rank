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
    /// Phiên bản công thức Hot Score ("hot-v2" từ 02/01: chỉ lượt cài tăng trên skills.sh). nil với bảng cũ.
    var scoreFormula: String? = nil
    /// Top lâu năm của skills.sh không có trên bảng hôm nay, kèm lý do (bộ gom 02/01).
    var coverage: [CoverageEntry] = []
    /// Mô hình đã đếm token SKILL.md; nil khi bộ gom không đếm được skill nào.
    var tokenModel: String? = nil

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
        scoreFormula = c.value(.scoreFormula, default: nil)
        coverage = (try? c.decode(Lossy<CoverageEntry>.self, forKey: .coverage).items) ?? []
        tokenModel = c.value(.tokenModel, default: nil)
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
    /// Đọc từ chính SKILL.md và thư mục skill (bộ gom 30/12). Không có khi bộ gom chưa đọc được file.
    let skillFile: SkillFileFacts?
    /// Fork, giấy phép, commit cuối, người đóng góp, đọc từ GitHub (bộ gom 31/12). Phần nào thiếu thì app ẩn dòng đó.
    let github: RepoFacts?

    // Bằng chứng thẩm định (bộ gom 02/01, src/board.ts). Bảng cũ không có: app ghi "chưa kiểm", không đoán.
    /// Mã ổn định: kho + thư mục + tên.
    var skillId: String? = nil
    var skillPath: String? = nil
    /// Ngày của số lượt cài (giờ Việt Nam); khác ngày bảng khi skills.sh lỗi và số được giữ từ hôm trước.
    var installsAt: String? = nil
    /// Sao của cả kho; chỉ để xem, không dùng xếp hạng.
    var repoStars: Int? = nil
    var repoStarsAt: String? = nil
    var maintenance: Maintenance? = nil
    var skillMd: SkillMdVersion? = nil
    var signals: SignalReport? = nil
    var scans: SkillScans? = nil
    /// Các bản SKILL.md đã thấy, mới nhất trước.
    var versions: [SkillVersion] = []
    var descriptionTokens: Int? = nil
    var skillMdTokens: Int? = nil

    var id: String { key }

    enum CodingKeys: String, CodingKey {
        case rank, key, name, repo, url, description, fields, gain, gainBasis, installs, stars, prs7d, prDays7d
        case discussion, sources, score, rankChange, safety, isNew, mentions, mentionCount, size, audit, skillFile, github
        case skillId, skillPath, installsAt, maintenance, skillMd, signals, scans, versions, descriptionTokens, skillMdTokens
        case repoStars = "repo_stars"
        case repoStarsAt = "repo_stars_at"
    }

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
        skillFile = c.value(.skillFile, default: nil)
        github = c.value(.github, default: nil)
        skillId = c.value(.skillId, default: nil)
        skillPath = c.value(.skillPath, default: nil)
        installsAt = c.value(.installsAt, default: nil)
        repoStars = c.value(.repoStars, default: nil)
        repoStarsAt = c.value(.repoStarsAt, default: nil)
        maintenance = c.value(.maintenance, default: nil)
        skillMd = c.value(.skillMd, default: nil)
        signals = c.value(.signals, default: nil)
        scans = c.value(.scans, default: nil)
        versions = (try? c.decodeIfPresent(Lossy<SkillVersion>.self, forKey: .versions))?.map(\.items) ?? []
        descriptionTokens = c.value(.descriptionTokens, default: nil)
        skillMdTokens = c.value(.skillMdTokens, default: nil)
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

extension BoardSkill {
    /// File SKILL.md của chính skill trên GitHub (đường dẫn bộ gom ghi khi đo độ dài).
    /// Không có kho hoặc không có đường dẫn thì không có link, không đoán.
    var skillFileURL: URL? {
        guard let repo, let path = size?.path, !repo.isEmpty, !path.isEmpty else { return nil }
        let encodedPath = path.split(separator: "/").map { String($0).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? String($0) }.joined(separator: "/")
        return URL(string: "https://github.com/\(repo)/blob/HEAD/\(encodedPath)")
    }
}

/// Số liệu GitHub của skill (src/sources/repofacts.ts): fork và giấy phép của kho, commit cuối và số người
/// đóng góp của riêng thư mục skill. contributorsMore: đã đủ 100 commit nên số người có thể còn nhiều hơn.
struct RepoFacts: Codable, Equatable {
    let forks: Int?
    let license: String?
    let lastCommit: String?
    let contributors: Int?
    let contributorsMore: Bool

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        forks = c.value(.forks, default: nil)
        license = c.value(.license, default: nil)
        lastCommit = c.value(.lastCommit, default: nil)
        contributors = c.value(.contributors, default: nil)
        contributorsMore = c.value(.contributorsMore, default: false)
    }

    /// Ngày của commit cuối, đọc từ chuỗi ISO 8601 GitHub ghi.
    var lastCommitDate: Date? {
        guard let lastCommit else { return nil }
        return ISO8601DateFormatter().date(from: lastCommit)
    }
}

/// Những gì bộ gom đọc thẳng từ SKILL.md và thư mục của skill, đúng chữ tác giả ghi.
struct SkillFileFacts: Codable, Equatable {
    /// `compatibility` trong phần đầu SKILL.md; nil khi tác giả không ghi.
    let compatibility: String?
    /// `license` trong phần đầu SKILL.md; nil khi không ghi.
    let license: String?
    /// `allowed-tools`; rỗng khi không ghi.
    let allowedTools: [String]
    /// Số lệnh terminal trong SKILL.md.
    let shellCommands: Int
    /// Số file script trong thư mục skill.
    let scriptFiles: Int

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        compatibility = c.value(.compatibility, default: nil)
        license = c.value(.license, default: nil)
        allowedTools = c.value(.allowedTools, default: [])
        shellCommands = c.value(.shellCommands, default: 0)
        scriptFiles = c.value(.scriptFiles, default: 0)
    }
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

/// Một dòng của tab Fields: một lĩnh vực, hoặc nhóm skill bộ gom chưa gắn lĩnh vực nào.
enum FieldFilter: Hashable {
    case field(SkillField)
    case none

    func matches(_ skill: BoardSkill) -> Bool {
        switch self {
        case .field(let f): return skill.fields.contains(f.rawValue)
        case .none: return skill.fields.isEmpty
        }
    }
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
        "anthropic-count-tokens": "Token count",
        "skill-versions": "SKILL.md version log",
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
        /// Từ 30/12 bộ gom ghi thêm tổng lượt cài và mức tăng của ngày đó; ngày cũ không có.
        var installs: Int? = nil
        var gain: Double? = nil
        var gainBasis: String? = nil
    }
}

// MARK: - Bằng chứng thẩm định (bộ gom 02/01)

/// Duy trì theo riêng thư mục skill trên GitHub (src/sources/repofacts.ts).
struct Maintenance: Codable, Equatable {
    /// "known" hoặc "unknown".
    let status: String
    let reason: String?
    let path: String?
    let lastCommit: String?
    let commits90d: Int?
    let commits90dMore: Bool
    let sourceUrl: String?
    let checkedAt: String?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = c.value(.status, default: "unknown")
        reason = c.value(.reason, default: nil)
        path = c.value(.path, default: nil)
        lastCommit = c.value(.lastCommit, default: nil)
        commits90d = c.value(.commits90d, default: nil)
        commits90dMore = c.value(.commits90dMore, default: false)
        sourceUrl = c.value(.sourceUrl, default: nil)
        checkedAt = c.value(.checkedAt, default: nil)
    }
}

/// Bản SKILL.md đang thấy: dấu vân tay, ngày thấy lần đầu, link file.
struct SkillMdVersion: Codable, Equatable {
    let fingerprint: String
    let firstSeen: String
    let path: String
    let sourceUrl: String?
}

/// Một bản SKILL.md trong sổ phiên bản (src/versions.ts).
struct SkillVersion: Codable, Equatable {
    let fingerprint: String
    let firstSeen: String
    let path: String
    let descriptionTokens: Int?
    let skillMdTokens: Int?
    /// Số dòng khớp theo từng loại dấu hiệu trong bản này.
    let signalCounts: [String: Int]?
    /// allowed-tools của bản này; nil khi bộ gom ghi bản này trước ngày có trường này.
    let allowedTools: [String]?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        fingerprint = try c.decode(String.self, forKey: .fingerprint)
        firstSeen = try c.decode(String.self, forKey: .firstSeen)
        path = c.value(.path, default: "")
        descriptionTokens = c.value(.descriptionTokens, default: nil)
        skillMdTokens = c.value(.skillMdTokens, default: nil)
        signalCounts = c.value(.signalCounts, default: nil)
        allowedTools = c.value(.allowedTools, default: nil)
    }
}

/// Dấu hiệu "skill đụng tới đâu" kèm dòng trích (src/sources/signals.ts). Không phải kết luận.
struct SignalReport: Codable, Equatable {
    let checked: [String]
    let counts: [String: Int]
    let hits: [SignalHit]
    let files: [String]

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        checked = c.value(.checked, default: [])
        counts = c.value(.counts, default: [:])
        hits = (try? c.decodeIfPresent(Lossy<SignalHit>.self, forKey: .hits))?.map(\.items) ?? []
        files = c.value(.files, default: [])
    }
}

struct SignalHit: Codable, Equatable {
    let kind: String
    let file: String
    let line: Int
    let quote: String
}

/// Kết quả riêng của từng dịch vụ quét mà trang skills.sh đang hiện. Không bao giờ gộp thành "an toàn".
struct SkillScans: Codable, Equatable {
    /// "audited", "not-audited" hoặc "unknown".
    let state: String
    let reason: String?
    let results: [AuditResult]
    let sourceUrl: String?
    let checkedAt: String?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        state = c.value(.state, default: "unknown")
        reason = c.value(.reason, default: nil)
        results = (try? c.decodeIfPresent(Lossy<AuditResult>.self, forKey: .results))?.map(\.items) ?? []
        sourceUrl = c.value(.sourceUrl, default: nil)
        checkedAt = c.value(.checkedAt, default: nil)
    }
}

/// Skill trong top lâu năm của skills.sh nhưng không có trên bảng hôm nay, kèm lý do.
struct CoverageEntry: Codable, Equatable, Identifiable {
    let skillsShId: String
    let key: String
    let name: String
    let repo: String?
    let installs: Int
    let allTimeRank: Int
    /// "ranked-below", "scan-flagged" hoặc "install-pattern".
    let reason: String
    let sourceUrl: String?

    var id: String { key }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        skillsShId = c.value(.skillsShId, default: "")
        key = try c.decode(String.self, forKey: .key)
        name = try c.decode(String.self, forKey: .name)
        repo = c.value(.repo, default: nil)
        installs = try c.decode(Int.self, forKey: .installs)
        allTimeRank = c.value(.allTimeRank, default: 0)
        reason = c.value(.reason, default: "ranked-below")
        sourceUrl = c.value(.sourceUrl, default: nil)
    }
}
