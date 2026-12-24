import Foundation

/// Hai skill đã lưu "cho lời khuyên giống nhau": tên và mô tả có chung ít nhất 3 từ có nghĩa
/// (bỏ các từ nối như "for", "and"). Chỉ dựa trên chữ của skill, không đoán thêm.
enum Overlap {
    static let minShared = 3

    private static let stopwords: Set<String> = [
        "a", "an", "and", "the", "for", "of", "to", "in", "on", "with", "by", "from", "into", "your", "you",
        "it", "its", "is", "are", "be", "as", "at", "or", "that", "this", "any", "all", "more", "before", "after",
        "skill", "skills", "claude", "agent", "agents", "code", "use", "using", "make", "makes", "like", "me",
    ]

    static func words(_ item: SavedSkill) -> Set<String> {
        let text = "\(item.name) \(item.summary ?? "")".lowercased()
        let parts = text.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return Set(parts.filter { $0.count >= 2 && !stopwords.contains($0) })
    }

    /// Cặp có nhiều từ chung nhất (từ 3 từ trở lên); hòa thì cặp lưu gần đây hơn đứng trước.
    static func bestPair(in items: [SavedSkill]) -> (SavedSkill, SavedSkill, shared: [String])? {
        var best: (SavedSkill, SavedSkill, [String])?
        let bags = items.map { ($0, words($0)) }
        for i in bags.indices {
            for j in bags.indices where j > i {
                let shared = bags[i].1.intersection(bags[j].1)
                guard shared.count >= minShared else { continue }
                if shared.count > (best?.2.count ?? 0) {
                    best = (bags[i].0, bags[j].0, shared.sorted())
                }
            }
        }
        return best.map { ($0.0, $0.1, $0.2) }
    }

    /// "UI, design and web" — viết hoa các từ viết tắt quen thuộc.
    static func list(_ words: [String]) -> String {
        let shown = words.prefix(3).map { w -> String in
            ["ui", "ux", "api", "css", "sql", "ios", "pr", "prd", "seo", "ai", "llm"].contains(w) ? w.uppercased() : w
        }
        switch shown.count {
        case 0: return ""
        case 1: return shown[0]
        default: return shown.dropLast().joined(separator: ", ") + " and " + shown.last!
        }
    }
}
