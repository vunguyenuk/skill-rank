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
    static let sourceCount = 9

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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let skill: BoardSkill
    let board: Board

    var body: some View {
        let parts = ScoreParts.parts(for: skill, board: board)
        let values = ScoreParts.rounded(parts, total: skill.score)
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.t("HOW THE SCORE ADDS UP"))
                .srFont(.monoLabel)
                .foregroundStyle(Color.sr.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(parts.enumerated()), id: \.element.id) { i, part in
                breakdownRow(part, points: values[i])
                    .accessibilityElement(children: .combine)
            }
        }
    }

    private func breakdownRow(_ part: ScorePart, points: Double) -> some View {
        let label = Text(part.label).srFont(.bodySM).foregroundStyle(Color.sr.textSecondary)
        let detail = Text(part.detail).srFont(.bodySM).foregroundStyle(Color.sr.textTertiary)
        let value = Text("+" + ScoreText.number(points, places: 3))
            .srFont(.labelMD).foregroundStyle(Color.sr.textPrimary).monospacedDigit()
        let icon = Image(part.icon).resizable().frame(width: 16, height: 16)
            .foregroundStyle(Color.sr.iconSecondary).accessibilityHidden(true)
        return ViewThatFits(in: .horizontal) {
            if !dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: SR.Space.s8) {
                    icon
                    label.fixedSize(horizontal: true, vertical: false)
                    detail.fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: SR.Space.s4)
                    value.fixedSize(horizontal: true, vertical: false)
                }
            }
            HStack(alignment: .top, spacing: SR.Space.s8) {
                icon.padding(.top, SR.Space.s4)
                VStack(alignment: .leading, spacing: SR.Space.s4) {
                    label
                    detail
                    value
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// Màn "How the hot score works", mở từ dòng tóm tắt của Today.
struct HotScoreExplainer: View {
    @Environment(\.dismiss) private var dismiss

    private let parts: [(label: String, weight: String, detail: String)] = [
        (L10n.t("Install growth"), L10n.t("Biggest"), L10n.t("New installs on skills.sh since the day before. This part counts the most.")),
        (L10n.t("Talked about"), L10n.t("Half as much"), L10n.t("Posts on Hacker News and Stack Overflow in the last 24 hours, with more for upvotes and comments.")),
        (L10n.t("Kept up to date"), L10n.t("Up to +1"), L10n.t("How many of the last 7 days the skill’s code got changes. 7 of 7 days adds 1.")),
        (L10n.t("Listed in many places"), L10n.t("+0.25 each"), L10n.t("How many of 10 skill lists include it. Each list after the first adds 0.25.")),
    ]
    private let notes = [
        L10n.t("Very large install and post counts are scaled down, so one huge skill can’t take over the board."),
        L10n.t("A source that fails that morning adds nothing. SkillRank never guesses a number."),
        L10n.t("Open any skill to see exactly how its score adds up."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SR.Space.s20) {
                VStack(alignment: .leading, spacing: SR.Space.s8) {
                    Text(L10n.t("How the hot score works"))
                        .srFont(.headingH3)
                        .foregroundStyle(Color.sr.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(L10n.t("Updated every morning at 7:00 from public sources"))
                        .srFont(.bodyMD)
                        .foregroundStyle(Color.sr.textSecondary)
                }
                Text(L10n.t("The hot score shows which skills people are picking up right now. Each morning SkillRank adds up 4 parts, all counted from public sources. A higher score means more is happening around the skill today."))
                    .srFont(.bodyLG)
                    .foregroundStyle(Color.sr.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: SR.Space.s16) {
                    Text(L10n.t("THE 4 PARTS"))
                        .srFont(.monoLabel)
                        .foregroundStyle(Color.sr.textSecondary)
                    ForEach(parts, id: \.label) { part in
                        VStack(alignment: .leading, spacing: SR.Space.s4) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(part.label)
                                    .srFont(.labelMD)
                                    .foregroundStyle(Color.sr.textPrimary)
                                Spacer(minLength: SR.Space.s8)
                                Text(part.weight)
                                    .srFont(.labelMD)
                                    .foregroundStyle(Color.sr.textSecondary)
                            }
                            Text(part.detail)
                                .srFont(.bodySM)
                                .foregroundStyle(Color.sr.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
                VStack(alignment: .leading, spacing: SR.Space.s12) {
                    ForEach(notes, id: \.self) { note in
                        Text(note)
                            .srFont(.bodySM)
                            .foregroundStyle(Color.sr.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.bottom, SR.Space.s20)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) {
            ZStack(alignment: .top) {
                Capsule().fill(Color.sr.borderStrong).frame(width: 36, height: 5).padding(.top, 6)
                    .accessibilityHidden(true)
                HStack {
                    Spacer()
                    Button(L10n.t("Done")) { dismiss() }
                        .srFont(.labelMD)
                        .foregroundStyle(Color.sr.textPrimary)
                        .padding(.horizontal, SR.Space.s20)
                        .frame(minHeight: SR.Size.controlLg)
                }
            }
            .frame(height: 44)
            .frame(maxWidth: .infinity)
            .background(Color.sr.bgRaised)
        }
        .background(Color.sr.bgRaised)
    }
}
