import SwiftUI

/// "What it asks for" (Figma 30/12): những gì SKILL.md đòi khi chạy, đếm thẳng trong file của tác giả.
/// Bộ gom chưa đọc được file thì không hiện thẻ, không đoán.
struct AsksForCard: View {
    let facts: SkillFileFacts

    var body: some View {
        DetailPanel {
            SectionTitle(title: L10n.t("What it asks for"))
            VStack(spacing: SR.Space.s8) {
                FactRow(label: L10n.t("Terminal commands in SKILL.md"),
                        value: facts.shellCommands == 0 ? L10n.t("None") : ScoreText.grouped(facts.shellCommands))
                FactRow(label: L10n.t("Extra tool permissions"),
                        value: facts.allowedTools.isEmpty ? L10n.t("None listed") : facts.allowedTools.joined(separator: ", "))
            }
            Text(L10n.t("Checked in the SKILL.md file"))
                .srFont(.monoBody)
                .foregroundStyle(Color.sr.textSecondary)
        }
    }
}

/// "Works with" và "License": chữ tác giả ghi trong phần đầu SKILL.md, giữ nguyên.
struct WorksWithCard: View {
    let facts: SkillFileFacts

    var body: some View {
        DetailPanel {
            VStack(alignment: .leading, spacing: SR.Space.s8) {
                SectionTitle(title: L10n.t("Works with"))
                Text(facts.compatibility ?? L10n.t("The author hasn't listed which models or agents this skill is made for."))
                    .srFont(.bodyMD)
                    .foregroundStyle(facts.compatibility == nil ? Color.sr.textSecondary : Color.sr.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
            VStack(alignment: .leading, spacing: SR.Space.s8) {
                SectionTitle(title: L10n.t("License"))
                Text(facts.license ?? L10n.t("Not listed"))
                    .srFont(.bodyMD)
                    .foregroundStyle(facts.license == nil ? Color.sr.textSecondary : Color.sr.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            Text(L10n.t("Both from the SKILL.md file"))
                .srFont(.monoBody)
                .foregroundStyle(Color.sr.textSecondary)
        }
    }
}

/// "Rank by day": hạng của skill trong 9 ngày gần nhất, lấy từ history.json của bộ gom.
/// Ngày skill không có trên bảng thì ghi "—".
struct RankDay: Identifiable, Equatable {
    let date: String
    let rank: Int?
    var id: String { date }
}

struct RankByDayCard: View {
    let days: [RankDay]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        DetailPanel {
            SectionTitle(title: L10n.t("Rank by day"))
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: SR.Space.s8) {
                    ForEach(days) { day in
                        FactRow(label: Self.label(day.date), value: day.rank.map { "#\($0)" } ?? "—")
                    }
                }
            } else {
                HStack(spacing: 0) {
                    ForEach(days) { day in
                        VStack(spacing: SR.Space.s4) {
                            Text(day.rank.map { "#\($0)" } ?? "—")
                                .srFont(.labelMD)
                                .foregroundStyle(day.rank == nil ? Color.sr.textTertiary : Color.sr.textPrimary)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Text(String(day.date.suffix(2)))
                                .srFont(.monoBody)
                                .foregroundStyle(Color.sr.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
            }
            if let first = days.first, let last = days.last {
                Text(L10n.choose("\(Self.label(first.date)) to \(Self.label(last.date))",
                                 "\(Self.label(first.date)) đến \(Self.label(last.date))"))
                    .srFont(.bodyMD)
                    .foregroundStyle(Color.sr.textSecondary)
            }
        }
    }

    private static func label(_ date: String) -> String {
        SRDate.boardDay(date).map(SRDate.shortDay) ?? date
    }

    private var spoken: String {
        days.map { "\(Self.label($0.date)): " + ($0.rank.map { L10n.choose("rank \($0)", "hạng \($0)") } ?? L10n.choose("not on the board", "không có trên bảng")) }
            .joined(separator: ", ")
    }
}

/// Một dòng nhãn bên trái, giá trị bên phải; xuống dòng khi chữ lớn.
struct FactRow: View {
    let label: String
    let value: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: SR.Space.s12) {
                Text(label).srFont(.bodyMD).foregroundStyle(Color.sr.textSecondary)
                Spacer(minLength: SR.Space.s8)
                Text(value).srFont(.labelMD).foregroundStyle(Color.sr.textPrimary)
                    .multilineTextAlignment(.trailing)
            }
            VStack(alignment: .leading, spacing: SR.Space.s4) {
                Text(label).srFont(.bodyMD).foregroundStyle(Color.sr.textSecondary)
                Text(value).srFont(.labelMD).foregroundStyle(Color.sr.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }
}
