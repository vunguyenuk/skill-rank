import SwiftUI

/// Bốn phần của điểm nóng, tính đúng như src/score.ts của bộ gom, từ các số có sẵn trong bảng:
/// ln(1 + mức tăng) + 0.5 × ln(1 + thảo luận) + số ngày có PR / 7 + 0.25 × (số nguồn − 1).
struct ScorePart: Identifiable {
    let id: String
    let label: String
    let detail: String
    let points: Double
    /// Icon 16 trước nhãn (Figma 24/12).
    var icon: String {
        switch id {
        case "growth": return "teera-analytics-01"
        case "talk": return "teera-bubble-chat"
        case "kept": return "teera-calendar-03"
        default: return "teera-link-01"
        }
    }
}

enum ScoreParts {
    static var sourceCount: Int { SourceInfo.totalSources }

    static func parts(for skill: BoardSkill, board: Board) -> [ScorePart] {
        let growth = skill.gainBasis == "none" ? 0 : log1p(max(0, skill.gain))
        let talk = 0.5 * log1p(max(0, skill.discussion))
        let kept = Double(min(7, max(0, skill.prDays7d))) / 7
        let listed = 0.25 * Double(max(0, skill.sources.count - 1))
        return [
            ScorePart(id: "growth", label: L10n.t("Install growth"), detail: growthDetail(skill), points: growth),
            ScorePart(id: "talk", label: L10n.t("Talked about"), detail: talkDetail(skill), points: talk),
            ScorePart(id: "kept", label: L10n.t("Kept up to date"), detail: L10n.choose("\(min(7, skill.prDays7d)) of 7 days", "\(min(7, skill.prDays7d))/7 ngày"), points: kept),
            ScorePart(id: "listed", label: L10n.t("Listed in many places"),
                      detail: L10n.choose("\(skill.sources.count) of \(sourceCount) lists", "\(skill.sources.count)/\(sourceCount) danh sách"), points: listed),
        ]
    }

    /// Làm tròn từng phần 3 chữ số như điểm tổng. Lệch do làm tròn (tối đa 0.002) dồn vào phần lớn nhất,
    /// để các phần cộng lại đúng bằng điểm trên bảng.
    static func rounded(_ parts: [ScorePart], total: Double) -> [Double] {
        var values = parts.map { ($0.points * 1000).rounded() / 1000 }
        let diff = ((total * 1000).rounded() - (values.reduce(0, +) * 1000).rounded()) / 1000
        if diff != 0, abs(diff) <= 0.002, let i = values.indices.max(by: { values[$0] < values[$1] }) {
            values[i] = ((values[i] + diff) * 1000).rounded() / 1000
        }
        return values
    }

    private static func growthDetail(_ skill: BoardSkill) -> String {
        guard skill.gainBasis != "none" else { return L10n.t("No data yet") }
        let unit = skill.installs == nil ? L10n.t("new stars") : L10n.t("new installs")
        return "\(ScoreText.grouped(Int(skill.gain))) \(unit)"
    }

    private static func talkDetail(_ skill: BoardSkill) -> String {
        if let n = skill.mentionCount { return L10n.choose("\(n) post\(n == 1 ? "" : "s") today", "\(n) bài viết hôm nay") }
        let n = skill.mentions?.count ?? 0
        // Bảng cũ chỉ giữ 3 bài đầu: có đủ 3 thì chỉ biết là từ 3 bài trở lên.
        if n >= 3 { return L10n.t("3+ posts today") }
        if n == 0 && skill.discussion > 0 { return L10n.t("Posts today") }
        return L10n.choose("\(n) post\(n == 1 ? "" : "s") today", "\(n) bài viết hôm nay")
    }

    private static func shortDate(_ date: String) -> String? {
        guard let d = SRDate.boardDay(date) else { return nil }
        return SRDate.shortDay(d)
    }
}

/// "HOW THE SCORE ADDS UP": mỗi phần một dòng: nhãn (Body/SM phụ), số ngắn (Body/SM mờ), điểm bên phải (Number/SM).
/// Không có dòng tổng: số to ở trên đã là tổng.
struct ScoreBreakdown: View {
    let skill: BoardSkill
    let board: Board

    var body: some View {
        let parts = ScoreParts.parts(for: skill, board: board)
        let values = ScoreParts.rounded(parts, total: skill.score)
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("HOW THE SCORE ADDS UP"))
                .srFont(.monoLabel)
                .foregroundStyle(Color.sr.textSecondary)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(parts.enumerated()), id: \.element.id) { i, part in
                HStack(alignment: .center, spacing: SR.Space.s12) {
                    HStack(alignment: .center, spacing: SR.Space.s8) {
                        Image(part.icon)
                            .resizable()
                            .frame(width: 16, height: 16)
                            .foregroundStyle(Color.sr.iconSecondary)
                            .accessibilityHidden(true)
                        Text(part.label)
                            .srFont(.bodySM)
                            .foregroundStyle(Color.sr.textSecondary)
                        Text(part.detail)
                            .srFont(.bodySM)
                            .foregroundStyle(Color.sr.textTertiary)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text("+" + ScoreText.number(values[i], places: 3))
                        .srFont(.labelMD)
                        .foregroundStyle(Color.sr.textPrimary)
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

