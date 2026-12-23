import Foundation

// Hình dạng latest.json mà bộ gom (src/board.ts) lưu lên Vercel Blob mỗi sáng.
// Mọi số trên màn lấy thẳng từ đây, không ước tính hay tự đặt.

struct Board: Codable, Equatable {
    let date: String
    let generatedAt: String
    let firstDay: Bool
    let comparedTo: String?
    let skills: [BoardSkill]
    let missing: [MissingSource]
    let safety: SafetyStats?
}

struct MissingSource: Codable, Equatable {
    let source: String
    let error: String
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

    var id: String { key }

    var isUnchecked: Bool { safety != "checked" }

    /// Chưa có số hôm qua để so, nên chưa có mức tăng.
    var hasNoGrowthYet: Bool { gainBasis == "none" || rankChange == nil }

    var publisher: String? { repo?.split(separator: "/").first.map(String.init) }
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
    ]

    /// Nguồn nào có logo trong Assets.
    static let logoAsset: [String: String] = [
        "github": "Logo-GitHub",
        "hackernews": "Logo-HackerNews",
        "stackoverflow": "Logo-StackOverflow",
        "awesome-list": "Logo-AwesomeList",
    ]

    /// Thứ tự ưu tiên khi chỉ hiện 2 nguồn: nguồn có lượt cài trước, rồi GitHub.
    static let priority = ["skills.sh", "github", "anthropic", "awesome-list", "hackernews",
                           "stackoverflow", "skillsmp", "claude-skills-hub", "claude-marketplaces"]

    /// Bộ gom đọc 9 nguồn (README của kho, bước A2).
    static let totalSources = 9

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

    struct HistoryPoint: Codable, Equatable {
        let rank: Int
        let score: Double
    }
}
