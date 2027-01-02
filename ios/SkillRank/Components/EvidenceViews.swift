import SwiftUI

// Các khối của hướng thẩm định (Figma 02/01, trang Mobile design, section 600:8364):
// Evidence Cell 599:1738, Evidence Card 600:8287, Signals Card 600:8318, Versions Card 600:8347,
// Evidence Skill Row 600:1768. Chữ và màu lấy từ Data/Evidence.swift; thiếu dữ liệu thì ô ghi đúng là thiếu.

extension EvidenceLevel {
    var color: Color {
        switch self {
        case .good: return Color.sr.statusSuccessFg
        case .caution: return Color.sr.statusWarningFg
        case .risk: return Color.sr.statusDangerFg
        case .unknown: return Color.sr.textTertiary
        }
    }
}

/// Chấm 8: tô kín khi có kết quả, vòng rỗng khi chưa biết (không dùng màu làm tín hiệu duy nhất: luôn có chữ đi kèm).
struct EvidenceDot: View {
    let level: EvidenceLevel

    var body: some View {
        Group {
            if level == .unknown {
                Circle().strokeBorder(level.color, lineWidth: 1.5)
            } else {
                Circle().fill(level.color)
            }
        }
        .frame(width: 8, height: 8)
        .accessibilityHidden(true)
    }
}

/// "SkillRank/Evidence Cell": ô viền riêng, chấm + tên, giá trị, dòng nguồn.
struct EvidenceCell: View {
    let fact: EvidenceFact
    @Environment(\.openURL) private var openURL

    var body: some View {
        if let url = fact.sourceURL {
            Button { openURL(url) } label: { content }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
                .accessibilityAddTraits(.isLink)
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
        }
    }

    private var label: String { "\(fact.title): \(fact.value). \(fact.detail)" }

    private var content: some View {
        VStack(alignment: .leading, spacing: SR.Space.s6) {
            HStack(spacing: SR.Space.s8) {
                EvidenceDot(level: fact.level)
                Text(fact.title)
                    .srFont(.bodySMMedium)
                    .foregroundStyle(Color.sr.textPrimary)
            }
            Text(fact.value)
                .srFont(.bodyLG)
                .foregroundStyle(Color.sr.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(fact.detail)
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SR.Space.s12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: SR.Radius.sm, style: .continuous)
            .strokeBorder(Color.sr.borderSubtle, lineWidth: 1))
        .contentShape(Rectangle())
    }
}

/// "SkillRank/Evidence Card": Before you install, 4 ô riêng, câu nhắc dưới cùng.
struct EvidenceCard: View {
    let skill: BoardSkill

    var body: some View {
        DetailPanel {
            SectionTitle(title: L10n.t("Before you install"))
                .padding(.bottom, SR.Space.s4)
            ForEach(Evidence.all(skill), id: \.title) { fact in
                EvidenceCell(fact: fact)
            }
            Text(L10n.choose("These are separate facts, not one score. A scan that finds nothing does not mean a skill is safe.",
                             "Đây là các dữ kiện riêng, không phải một điểm. Quét không thấy gì không có nghĩa là skill an toàn."))
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// "SkillRank/Signals Card": What it can touch. Mỗi loại một dòng; thấy thì trích dòng đầu kèm số dòng.
struct SignalsCard: View {
    let skill: BoardSkill

    var body: some View {
        let lines = Evidence.signalLines(skill)
        let read = skill.signals != nil
        DetailPanel {
            SectionTitle(title: L10n.choose("What it can touch", "Skill đụng tới đâu"))
                .padding(.bottom, SR.Space.s4)
            ForEach(lines) { line in
                VStack(alignment: .leading, spacing: SR.Space.s8) {
                    HStack(spacing: SR.Space.s8) {
                        EvidenceDot(level: line.count == nil ? .unknown : (line.count! > 0 ? .caution : .good))
                        Text(line.label)
                            .srFont(.bodyMD)
                            .foregroundStyle(Color.sr.textPrimary)
                        Spacer(minLength: SR.Space.s8)
                        Text(status(line))
                            .srFont(.bodySM)
                            .foregroundStyle(line.count.map { $0 > 0 } == true ? Color.sr.statusWarningText : Color.sr.textTertiary)
                    }
                    .frame(minHeight: 28)
                    if let hit = line.firstHit {
                        Text(L10n.choose("\(fileName(hit.file)) line \(hit.line): ", "\(fileName(hit.file)) dòng \(hit.line): ") + hit.quote)
                            .srFont(.monoBodyLoose)
                            .foregroundStyle(Color.sr.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(SR.Space.s8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.sr.bgMuted, in: RoundedRectangle(cornerRadius: SR.Radius.sm, style: .continuous))
                            .textSelection(.enabled)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Text(footnote(read: read))
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func status(_ line: Evidence.SignalLine) -> String {
        guard let count = line.count else { return L10n.choose("Not read yet", "Chưa đọc") }
        if count == 0 { return L10n.choose("Not seen", "Không thấy") }
        return L10n.choose("Seen · \(count) line\(count == 1 ? "" : "s")", "Thấy · \(count) dòng")
    }

    private func fileName(_ path: String) -> String {
        path.split(separator: "/").last.map(String.init) ?? path
    }

    private func footnote(read: Bool) -> String {
        guard read, let report = skill.signals else {
            return L10n.choose("SkillRank reads SKILL.md and the scripts in its folder at the 7:00 run. This skill has not been read yet.",
                               "SkillRank đọc SKILL.md và các script trong thư mục skill lúc 7:00. Skill này chưa được đọc.")
        }
        let files = report.files.count
        return L10n.choose("SkillRank read \(files) file\(files == 1 ? "" : "s") (SKILL.md and scripts) for \(report.checked.count) signals. A file may not say everything.",
                           "SkillRank đã đọc \(files) file (SKILL.md và script) để tìm \(report.checked.count) dấu hiệu. File có thể không ghi hết mọi thứ.")
    }
}

/// "SkillRank/Versions Card": mỗi lần SKILL.md đổi là một dòng, mới nhất trên.
struct VersionsCard: View {
    let skill: BoardSkill
    @Environment(\.openURL) private var openURL

    var body: some View {
        let lines = Evidence.versionLines(skill)
        DetailPanel {
            SectionTitle(title: L10n.choose("Versions", "Các phiên bản"))
                .padding(.bottom, SR.Space.s4)
            if lines.isEmpty {
                Text(L10n.choose("Not read yet", "Chưa đọc"))
                    .srFont(.bodyMD)
                    .foregroundStyle(Color.sr.textSecondary)
            } else {
                ForEach(lines) { line in
                    VStack(alignment: .leading, spacing: SR.Space.s2) {
                        Text(line.day)
                            .srFont(.titleMD)
                            .foregroundStyle(Color.sr.textPrimary)
                        Text(line.summary)
                            .srFont(.bodyMD)
                            .foregroundStyle(Color.sr.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Text(L10n.choose("A new row is added each time SKILL.md changes.", "Mỗi lần SKILL.md đổi sẽ có thêm một dòng."))
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textTertiary)
            if let url = skill.skillFileURL {
                Button { openURL(url) } label: {
                    Text(L10n.choose("Read the current SKILL.md", "Đọc SKILL.md hiện tại"))
                        .srFont(.labelMD)
                        .foregroundStyle(Color.sr.accentEmberText)
                        .frame(minHeight: SR.Size.controlLg, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
            }
        }
    }
}

/// Hot Score riêng, không gộp với bằng chứng: chỉ lượt cài tăng trên skills.sh (công thức hot-v2).
struct HotScoreCard: View {
    let skill: BoardSkill
    let board: Board
    let gains: [Double?]
    let dates: [String]

    var body: some View {
        DetailPanel {
            SectionTitle(title: L10n.choose("Hot Score", "Điểm xu hướng"),
                         subtitle: L10n.choose("How fast installs grow on skills.sh. Not a quality score.",
                                               "Lượt cài tăng nhanh cỡ nào trên skills.sh. Không phải điểm chất lượng."))
            VStack(alignment: .leading, spacing: SR.Space.s4) {
                Text(ScoreText.number(skill.score, places: 3))
                    .srFont(.numberHero)
                    .foregroundStyle(Color.sr.textPrimary)
                    .monospacedDigit()
                Text(gainLine)
                    .srFont(.bodyMD)
                    .foregroundStyle(Color.sr.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            Text(formulaLine)
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
            DailyChart(series: gains, dates: dates,
                       subtitle: chartSubtitle,
                       note: nil,
                       title: L10n.choose("Installs gained per day", "Lượt cài tăng mỗi ngày"),
                       emptyText: L10n.choose("No daily install numbers yet.", "Chưa có số lượt cài theo ngày."),
                       gapText: L10n.choose("Gaps are days with no daily install number.", "Chỗ trống là ngày không có số lượt cài."))
        }
    }

    private var gainLine: String {
        guard skill.gainBasis == "installs" else {
            return L10n.choose("No install growth yet: skills.sh needs two days of numbers.", "Chưa có mức tăng: cần số của hai ngày trên skills.sh.")
        }
        var line = L10n.choose("+\(ScoreText.grouped(Int(skill.gain))) installs in the last day on skills.sh",
                               "+\(ScoreText.grouped(Int(skill.gain))) lượt cài trong ngày trên skills.sh")
        if let at = skill.installsAt, at != board.date {
            line += L10n.choose(" · number from \(Evidence.displayDay(at)), skills.sh did not answer today",
                                " · số của ngày \(Evidence.displayDay(at)), hôm nay skills.sh không trả lời")
        }
        return line
    }

    private var formulaLine: String {
        let version = board.scoreFormula ?? "hot-v1"
        return version == "hot-v2"
            ? L10n.choose("Hot Score = ln(1 + installs gained) · formula hot-v2", "Điểm = ln(1 + lượt cài tăng) · công thức hot-v2")
            : L10n.choose("This board uses an older formula (\(version)).", "Bảng này dùng công thức cũ (\(version)).")
    }

    private var chartSubtitle: String {
        let n = gains.compactMap { $0 }.count
        return L10n.choose("\(n) day\(n == 1 ? "" : "s") of daily install numbers from skills.sh",
                           "\(n) ngày có số lượt cài theo ngày từ skills.sh")
    }
}

/// "SkillRank/Evidence Skill Row": tên + kho, số bên phải, mô tả 2 dòng, ba chấm bằng chứng.
struct EvidenceSkillRow: View {
    let skill: BoardSkill
    /// Chữ bên phải (lượt cài tăng hôm nay, 7 ngày, hay tổng). nil thì không hiện.
    let metric: String?
    var showsDivider = true
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let safety = Evidence.safety(skill)
        let maintenance = Evidence.maintenance(skill)
        let compatibility = Evidence.compatibility(skill)
        VStack(alignment: .leading, spacing: SR.Space.s8) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: SR.Space.s4) {
                    Text(skill.name)
                        .srFont(.titleMD)
                        .foregroundStyle(Color.sr.textPrimary)
                    if let repo = skill.repo {
                        Text(repo)
                            .srFont(.monoBody)
                            .foregroundStyle(Color.sr.textTertiary)
                    }
                    if let metric {
                        Text(metric)
                            .srFont(.bodySMMedium)
                            .foregroundStyle(Color.sr.textPrimary)
                            .monospacedDigit()
                    }
                }
            } else {
            HStack(alignment: .firstTextBaseline, spacing: SR.Space.s8) {
                Text(skill.name)
                    .srFont(.titleMD)
                    .foregroundStyle(Color.sr.textPrimary)
                    .lineLimit(1)
                    .layoutPriority(1)
                if let repo = skill.repo {
                    Text(repo)
                        .srFont(.monoBody)
                        .foregroundStyle(Color.sr.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: SR.Space.s8)
                if let metric {
                    Text(metric)
                        .srFont(.bodySMMedium)
                        .foregroundStyle(Color.sr.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            }
            if let description = skill.description, !description.isEmpty {
                Text(description)
                    .srFont(.bodyMD)
                    .foregroundStyle(Color.sr.textSecondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SR.Space.s12) { dots(safety, maintenance, compatibility) }
                VStack(alignment: .leading, spacing: SR.Space.s4) { dots(safety, maintenance, compatibility) }
            }
        }
        .padding(.vertical, SR.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) {
            if showsDivider { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([skill.name, skill.repo, metric, skill.description,
                             "\(safety.title): \(safety.value)", "\(maintenance.title): \(maintenance.value)",
                             "\(compatibility.title): \(compatibility.value)"].compactMap { $0 }.joined(separator: ". "))
    }

    @ViewBuilder
    private func dots(_ safety: EvidenceFact, _ maintenance: EvidenceFact, _ compatibility: EvidenceFact) -> some View {
        // Figma 600:1768: một hàng "Safety · Maintenance · Compatibility unknown". Chưa biết thì chấm là vòng rỗng
        // (khác hình, không chỉ khác màu); chữ đầy đủ nằm trong nhãn đọc màn hình của cả dòng.
        dot(safety.level, safety.title)
        dot(maintenance.level, maintenance.title)
        dot(compatibility.level, compatibility.level == .unknown ? L10n.choose("Compatibility unknown", "Chưa rõ tương thích") : compatibility.title)
    }

    private func dot(_ level: EvidenceLevel, _ label: String) -> some View {
        HStack(spacing: SR.Space.s6) {
            EvidenceDot(level: level)
            Text(label)
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textSecondary)
                .lineLimit(1)
        }
    }
}
