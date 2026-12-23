import SwiftUI

/// Bốn phần của điểm nóng, tính đúng như src/score.ts của bộ gom, từ các số có sẵn trong bảng:
/// ln(1 + mức tăng) + 0.5 × ln(1 + thảo luận) + số ngày có PR / 7 + 0.25 × (số nguồn − 1).
struct ScorePart: Identifiable {
    let id: String
    let label: String
    let detail: String
    let points: Double
}

enum ScoreParts {
    static let sourceCount = 9

    static func parts(for skill: BoardSkill, board: Board) -> [ScorePart] {
        let growth = skill.gainBasis == "none" ? 0 : log1p(max(0, skill.gain))
        let talk = 0.5 * log1p(max(0, skill.discussion))
        let kept = Double(min(7, max(0, skill.prDays7d))) / 7
        let listed = 0.25 * Double(max(0, skill.sources.count - 1))
        return [
            ScorePart(id: "growth", label: "Install growth", detail: growthDetail(skill, board), points: growth),
            ScorePart(id: "talk", label: "Talked about", detail: talkDetail(skill), points: talk),
            ScorePart(id: "kept", label: "Kept up to date",
                      detail: "Code changes on \(skill.prDays7d) of the last 7 days", points: kept),
            ScorePart(id: "listed", label: "Listed in many places",
                      detail: "On \(skill.sources.count) of \(sourceCount) skill lists, 0.25 for each after the first", points: listed),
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

    private static func growthDetail(_ skill: BoardSkill, _ board: Board) -> String {
        guard skill.gainBasis != "none" else { return "No earlier board to compare with yet" }
        let unit = skill.installs == nil ? "GitHub stars" : "installs"
        let since = board.comparedTo.flatMap(shortDate).map { " since \($0)" } ?? " since the last board"
        return "\(ScoreText.grouped(Int(skill.gain))) more \(unit)\(since)"
    }

    private static func talkDetail(_ skill: BoardSkill) -> String {
        if let n = skill.mentionCount {
            return "\(n) post\(n == 1 ? "" : "s") on Hacker News or Stack Overflow today"
        }
        let n = skill.mentions?.count ?? 0
        // Bảng cũ chỉ giữ 3 bài đầu: có đủ 3 thì chỉ biết là từ 3 bài trở lên.
        if n >= 3 { return "3 or more posts on Hacker News or Stack Overflow today" }
        if n == 0 && skill.discussion > 0 { return "Posts on Hacker News or Stack Overflow today" }
        return "\(n) post\(n == 1 ? "" : "s") on Hacker News or Stack Overflow today"
    }

    private static func shortDate(_ date: String) -> String? {
        let parse = DateFormatter()
        parse.locale = Locale(identifier: "en_US_POSIX")
        parse.timeZone = TimeZone(identifier: "UTC")
        parse.dateFormat = "yyyy-MM-dd"
        guard let d = parse.date(from: date) else { return nil }
        let out = DateFormatter()
        out.locale = Locale(identifier: "en_US")
        out.timeZone = TimeZone(identifier: "UTC")
        out.dateFormat = "MMM d"
        return out.string(from: d)
    }
}

/// "HOW THE SCORE ADDS UP": 4 dòng nhãn + chi tiết + điểm, vạch ngăn, rồi "Hot score today".
struct ScoreBreakdown: View {
    let skill: BoardSkill
    let board: Board

    var body: some View {
        let parts = ScoreParts.parts(for: skill, board: board)
        let values = ScoreParts.rounded(parts, total: skill.score)
        VStack(alignment: .leading, spacing: SR.Space.s12) {
            Text("HOW THE SCORE ADDS UP")
                .srFont(.monoLabel)
                .foregroundStyle(Color.sr.textSecondary)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(parts.enumerated()), id: \.element.id) { i, part in
                HStack(alignment: .top, spacing: SR.Space.s12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(part.label)
                            .srFont(.labelMD)
                            .foregroundStyle(Color.sr.textPrimary)
                        Text(part.detail)
                            .srFont(.bodySM)
                            .foregroundStyle(Color.sr.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text("+" + ScoreText.number(values[i], places: 3))
                        .srFont(.labelMD)
                        .foregroundStyle(values[i] > 0 ? Color.sr.textPrimary : Color.sr.textTertiary)
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
            Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
            HStack {
                Text("Hot score today")
                    .srFont(.labelMD)
                    .foregroundStyle(Color.sr.textPrimary)
                Spacer()
                Text(ScoreText.number(skill.score, places: 3))
                    .srFont(.labelMD)
                    .foregroundStyle(Color.sr.textPrimary)
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// Màn "How the hot score works", mở từ dòng tóm tắt của Today.
struct HotScoreExplainer: View {
    @Environment(\.dismiss) private var dismiss

    private let parts: [(label: String, weight: String, detail: String)] = [
        ("Install growth", "Biggest", "New installs on skills.sh since the day before. This part counts the most."),
        ("Talked about", "Half as much", "Posts on Hacker News and Stack Overflow in the last 24 hours, with more for upvotes and comments."),
        ("Kept up to date", "Up to +1", "How many of the last 7 days the skill’s code got changes. 7 of 7 days adds 1."),
        ("Listed in many places", "+0.25 each", "How many of 9 skill lists include it. Each list after the first adds 0.25."),
    ]
    private let notes = [
        "Very large install and post counts are scaled down, so one huge skill can’t take over the board.",
        "A source that fails that morning adds nothing. SkillRank never guesses a number.",
        "Open any skill to see exactly how its score adds up.",
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SR.Space.s20) {
                VStack(alignment: .leading, spacing: SR.Space.s8) {
                    Text("How the hot score works")
                        .srFont(.headingH3)
                        .foregroundStyle(Color.sr.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("Updated every morning at 7:00 from public sources")
                        .srFont(.bodyMD)
                        .foregroundStyle(Color.sr.textSecondary)
                }
                Text("The hot score shows which skills people are picking up right now. Each morning SkillRank adds up 4 parts, all counted from public sources. A higher score means more is happening around the skill today.")
                    .srFont(.bodyLG)
                    .foregroundStyle(Color.sr.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: SR.Space.s16) {
                    Text("THE 4 PARTS")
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
                    Button("Done") { dismiss() }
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
