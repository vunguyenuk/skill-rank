import SwiftUI
import UIKit

// Các thẻ của trang chi tiết skill theo Figma "Skill detail" 504:9514 (Vu duyệt 31/12).
// Mọi số lấy từ latest.json / history.json của bộ gom; số nào không có thì ẩn dòng hoặc ẩn thẻ.

/// "Stats strip": 4 con số trên một hàng, ngăn bằng vạch mảnh.
struct StatsStrip: View {
    let stats: [(value: String, label: String)]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: SR.Space.s8) {
                ForEach(Array(stats.enumerated()), id: \.offset) { _, stat in
                    HStack {
                        Text(stat.label).srFont(.bodyMD).foregroundStyle(Color.sr.textSecondary)
                        Spacer(minLength: SR.Space.s8)
                        Text(stat.value).srFont(.labelMD).foregroundStyle(Color.sr.textPrimary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        } else {
            HStack(spacing: 0) {
                ForEach(Array(stats.enumerated()), id: \.offset) { index, stat in
                    if index > 0 { Rectangle().fill(Color.sr.borderDefault).frame(width: 1, height: 36) }
                    VStack(spacing: 2) {
                        Text(stat.value)
                            .srFont(.labelMD)
                            .foregroundStyle(Color.sr.textPrimary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(stat.label)
                            .srFont(.captionRegular)
                            .foregroundStyle(Color.sr.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.vertical, SR.Space.s12)
        }
    }
}

/// "When you install it": hai điều đếm trong SKILL.md, dấu tick khi không có, chấm cam khi có.
struct InstallChecksCard: View {
    let facts: SkillFileFacts

    var body: some View {
        DetailPanel {
            SectionTitle(title: L10n.t("When you install it"))
            VStack(alignment: .leading, spacing: SR.Space.s12) {
                check(ok: facts.shellCommands == 0,
                      text: facts.shellCommands == 0 ? L10n.t("It runs no terminal commands")
                        : L10n.choose("It runs \(facts.shellCommands) terminal command\(facts.shellCommands == 1 ? "" : "s")",
                                      "Nó chạy \(facts.shellCommands) lệnh terminal"))
                check(ok: facts.allowedTools.isEmpty,
                      text: facts.allowedTools.isEmpty ? L10n.t("It asks for no extra tool permissions")
                        : L10n.choose("It asks to use \(facts.allowedTools.joined(separator: ", "))",
                                      "Nó xin dùng \(facts.allowedTools.joined(separator: ", "))"))
            }
            Text(L10n.t("Checked in the SKILL.md file"))
                .srFont(.monoBody)
                .foregroundStyle(Color.sr.textSecondary)
        }
    }

    private func check(ok: Bool, text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Group {
                if ok {
                    Image("hi-check").renderingMode(.template).resizable()
                        .frame(width: 16, height: 16)
                        .foregroundStyle(Color.sr.statusSuccessText)
                } else {
                    Circle().fill(Color.sr.accentEmber).frame(width: 8, height: 8).frame(width: 16, height: 16)
                }
            }
            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
            .accessibilityHidden(true)
            Text(text)
                .srFont(.bodyLG)
                .foregroundStyle(Color.sr.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// "Usage": lượt cài hôm nay, hạng hôm nay, số nguồn có skill, số ngày trên bảng và hạng theo ngày.
struct UsageCard: View {
    let skill: BoardSkill
    let board: Board
    /// Hạng theo ngày từ history.json (ngày không có trên bảng là nil). Không có history.json thì rỗng.
    let days: [RankDay]

    var body: some View {
        DetailPanel {
            HStack(alignment: .firstTextBaseline) {
                Text(L10n.t("Usage"))
                    .srFont(.titleMD)
                    .foregroundStyle(Color.sr.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: SR.Space.s8)
                if let updated {
                    Text(updated)
                        .srFont(.monoBody)
                        .foregroundStyle(Color.sr.textSecondary)
                }
            }
            HStack(alignment: .top, spacing: SR.Space.s12) {
                if let gain = gainMetric { metric(value: gain.value, label: gain.label) }
                metric(value: "#\(skill.rank)", label: rankCaption)
            }
            Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
            meter(label: L10n.t("Sources listing it"), count: skill.sources.count, of: SourceInfo.totalSources, color: Color.sr.accentEmber)
            if !days.isEmpty {
                let onBoard = days.filter { $0.rank != nil }.count
                meter(label: L10n.t("Days on the board"), count: onBoard, of: days.count, color: Color.sr.textPrimary)
                Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
                HStack(alignment: .firstTextBaseline) {
                    Text(rankRangeLabel)
                        .srFont(.bodyMD)
                        .foregroundStyle(Color.sr.textSecondary)
                    Spacer(minLength: SR.Space.s8)
                    Text(rankSummary)
                        .srFont(.labelMD)
                        .foregroundStyle(Color.sr.textPrimary)
                        .multilineTextAlignment(.trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// Giờ bộ gom tạo bảng, theo giờ của máy.
    private var updated: String? {
        guard let date = Self.parseDate(board.generatedAt) else { return nil }
        let f = SRDate.formatter(template: "MMMd jj:mm", locale: L10n.locale, timeZone: .current)
        return L10n.choose("Updated \(f.string(from: date))", "Cập nhật \(f.string(from: date))")
    }

    /// generatedAt của bộ gom có phần nghìn giây ("2026-12-31T00:10:05.171Z"); bản cũ có thể không có.
    static func parseDate(_ text: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: text) ?? ISO8601DateFormatter().date(from: text)
    }

    private var gainMetric: (value: String, label: String)? {
        guard skill.gainBasis != "none" else { return nil }
        let value = "+" + ScoreText.grouped(Int(skill.gain))
        if skill.installs == nil { return (value, L10n.t("stars today on GitHub")) }
        return (value, L10n.t("installs today on skills.sh"))
    }

    private var rankCaption: String {
        if skill.isNew { return L10n.t("rank today, new on the board") }
        guard let delta = skill.rankChange else { return L10n.t("rank today") }
        if delta > 0 { return L10n.choose("rank today, up \(delta)", "hạng hôm nay, tăng \(delta)") }
        if delta < 0 { return L10n.choose("rank today, down \(-delta)", "hạng hôm nay, giảm \(-delta)") }
        return L10n.t("rank today, no change")
    }

    private var rankRangeLabel: String {
        guard let first = days.first, let last = days.last else { return L10n.t("Rank") }
        return L10n.choose("Rank, \(Self.day(first.date)) to \(Self.day(last.date))",
                           "Hạng, \(Self.day(first.date)) đến \(Self.day(last.date))")
    }

    private var rankSummary: String {
        let ranks = days.compactMap(\.rank)
        guard let best = ranks.min(), let worst = ranks.max() else { return "—" }
        if best == worst && ranks.count == days.count {
            return L10n.choose("#\(best) every day", "#\(best) mọi ngày")
        }
        return best == worst ? "#\(best)" : L10n.choose("#\(best) to #\(worst)", "#\(best) đến #\(worst)")
    }

    private static func day(_ date: String) -> String {
        SRDate.boardDay(date).map(SRDate.shortDay) ?? date
    }

    private func metric(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: SR.Space.s4) {
            Text(value)
                .srFont(.numberHero)
                .foregroundStyle(Color.sr.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .srFont(.bodySM)
                .foregroundStyle(Color.sr.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func meter(label: String, count: Int, of total: Int, color: Color) -> some View {
        VStack(alignment: .leading, spacing: SR.Space.s8) {
            HStack(alignment: .firstTextBaseline) {
                Text(label).srFont(.bodyMD).foregroundStyle(Color.sr.textSecondary)
                Spacer(minLength: SR.Space.s8)
                Text(L10n.choose("\(count) of \(total)", "\(count) trên \(total)"))
                    .srFont(.labelMD).foregroundStyle(Color.sr.textPrimary)
            }
            TickMeter(fraction: total > 0 ? Double(count) / Double(total) : 0, color: color)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Vạch đếm của Teera (như thẻ so sánh): 40 vạch, phần đã có tô màu.
struct TickMeter: View {
    let fraction: Double
    let color: Color
    var height: CGFloat = 16

    var body: some View {
        GeometryReader { g in
            let count = 40
            let gap = min(CGFloat(4), max(0, g.size.width / CGFloat(count * 3)))
            let width = max(0, (g.size.width - CGFloat(count - 1) * gap) / CGFloat(count))
            HStack(spacing: gap) {
                ForEach(0..<count, id: \.self) { i in
                    Capsule()
                        .fill(i < Int((min(1, max(0, fraction)) * Double(count)).rounded()) ? color : Color.sr.borderSubtle)
                        .frame(width: width, height: height)
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

struct RankDay: Identifiable, Equatable {
    let date: String
    let rank: Int?
    var id: String { date }
}

/// "Quick stats" (Figma 528:250): số GitHub của kho và của riêng thư mục skill. Dòng nào thiếu số thì ẩn.
struct QuickStatsCard: View {
    let skill: BoardSkill
    @Environment(\.openURL) private var openURL

    private struct Row: Identifiable {
        let icon: String
        let label: String
        let value: String
        var mono = false
        var id: String { label }
    }

    private var rows: [Row] {
        var out: [Row] = []
        let gh = skill.github
        if let forks = gh?.forks { out.append(Row(icon: "hi-git-fork", label: L10n.t("Forks"), value: ScoreText.grouped(forks), mono: true)) }
        if let date = gh?.lastCommitDate {
            let f = SRDate.formatter(template: "MMMdyyyy", locale: L10n.locale, timeZone: .current)
            out.append(Row(icon: "hi-git-commit", label: L10n.t("Last commit"), value: f.string(from: date)))
        }
        if let n = gh?.contributors {
            out.append(Row(icon: "hi-user-multiple", label: L10n.t("Contributors"),
                           value: gh?.contributorsMore == true ? "\(n)+" : "\(n)", mono: true))
        }
        if let license = licenseText { out.append(Row(icon: "hi-justice-scale", label: L10n.t("License"), value: license, mono: true)) }
        if let field = skill.fields.first.flatMap(SkillField.init(rawValue:)) {
            out.append(Row(icon: FieldFilter.field(field).icon, label: L10n.t("Field"), value: L10n.t(field.rawValue)))
        }
        if let facts = skill.skillFile {
            out.append(Row(icon: "hi-ai-chip", label: L10n.t("Works with"), value: facts.compatibility ?? L10n.t("Not listed")))
        }
        return out
    }

    /// Giấy phép tác giả ghi trong SKILL.md; "Complete terms in LICENSE.txt" thì ghi gọn tên file.
    /// SKILL.md không ghi thì dùng mã giấy phép GitHub nhận ra cho cả kho.
    private var licenseText: String? {
        if let text = skill.skillFile?.license {
            if let file = text.range(of: #"[A-Za-z0-9_.-]*LICEN[CS]E[A-Za-z0-9_.-]*"#, options: .regularExpression) {
                return String(text[file])
            }
            return text
        }
        return skill.github?.license
    }

    var body: some View {
        let list = rows
        if !list.isEmpty || skill.repo != nil {
            DetailPanel {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.t("Quick stats"))
                        .srFont(.titleMD)
                        .foregroundStyle(Color.sr.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: SR.Space.s8)
                    if skill.github != nil {
                        Text(L10n.t("Repo · this skill"))
                            .srFont(.monoBody)
                            .foregroundStyle(Color.sr.textSecondary)
                    }
                }
                VStack(spacing: 0) {
                    ForEach(list) { row in statRow(row) }
                    if let repo = skill.repo, let url = URL(string: "https://github.com/\(repo)") {
                        Rectangle().fill(Color.sr.borderSubtle).frame(height: 1).padding(.vertical, SR.Space.s8)
                        Button { openURL(url) } label: {
                            HStack(spacing: SR.Space.s8) {
                                statRow(Row(icon: "hi-github-outline", label: L10n.t("Source"), value: repo, mono: true))
                                Image("hi-link-square").renderingMode(.template).resizable()
                                    .frame(width: 14, height: 14)
                                    .foregroundStyle(Color.sr.iconSecondary)
                                    .accessibilityHidden(true)
                            }
                            .frame(minHeight: SR.Size.controlLg)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityHint(L10n.choose("Opens the repository on GitHub", "Mở kho trên GitHub"))
                    }
                }
            }
        }
    }

    private func statRow(_ row: Row) -> some View {
        HStack(spacing: 10) {
            Image(row.icon).renderingMode(.template).resizable()
                .frame(width: 18, height: 18)
                .foregroundStyle(Color.sr.iconSecondary)
                .accessibilityHidden(true)
            Text(row.label)
                .srFont(.bodyLG)
                .foregroundStyle(Color.sr.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(row.value)
                .srFont(row.mono ? .monoBodyLoose : .labelMD)
                .foregroundStyle(Color.sr.textPrimary)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
        }
        .frame(minHeight: 40)
        .accessibilityElement(children: .combine)
    }
}

/// "Install it yourself" (Figma 522:19): chọn agent, ba cách cài, lệnh của skills CLI và nút Copy.
/// Lệnh theo README của vercel-labs/skills: add … --skill … -a <agent>, thêm -g cho mọi dự án, use …@… --agent để chạy thử.
struct InstallCard: View {
    let skill: BoardSkill
    @State private var agent: Agent = .claudeCode
    @State private var mode: Mode = .project
    @State private var copied = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Agent: String, CaseIterable, Identifiable {
        case claudeCode = "claude-code", codex
        var id: String { rawValue }
        var title: String { self == .claudeCode ? "Claude Code" : "Codex" }
    }

    enum Mode: CaseIterable, Identifiable {
        case project, global, once
        var id: Self { self }
        var title: String {
            switch self {
            case .project: return L10n.t("Project")
            case .global: return L10n.t("Global")
            case .once: return L10n.t("Try once")
            }
        }
    }

    /// Lệnh chỉ dựng được khi biết kho; không có kho thì không hiện thẻ.
    static func command(repo: String, name: String, agent: Agent, mode: Mode) -> String {
        switch mode {
        case .project: return "npx skills add \(repo) --skill \(name) -a \(agent.rawValue)"
        case .global: return "npx skills add \(repo) --skill \(name) -a \(agent.rawValue) -g"
        case .once: return "npx skills use \(repo)@\(name) --agent \(agent.rawValue)"
        }
    }

    private var note: String {
        switch mode {
        case .project: return L10n.t("Adds it to this project only")
        case .global: return L10n.t("Makes it available across your projects")
        case .once: return L10n.choose("Opens \(agent.title) with it, without installing", "Mở \(agent.title) với skill này, không cài")
        }
    }

    var body: some View {
        if let repo = skill.repo {
            let command = Self.command(repo: repo, name: skill.name, agent: agent, mode: mode)
            DetailPanel {
                HStack {
                    SectionTitle(title: L10n.t("Install it yourself"))
                    Spacer(minLength: SR.Space.s8)
                    Menu {
                        Picker(L10n.t("Agent"), selection: $agent) {
                            ForEach(Agent.allCases) { Text($0.title).tag($0) }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(agent.title).srFont(.bodySMMedium).foregroundStyle(Color.sr.textPrimary)
                            Image("hi-chevron-down").renderingMode(.template).resizable()
                                .frame(width: 12, height: 12).foregroundStyle(Color.sr.iconSecondary)
                        }
                        .padding(.horizontal, 13)
                        .frame(minHeight: 32)
                        .background(Color.sr.bgSubtle, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.sr.borderDefault, lineWidth: 1))
                        .frame(minHeight: SR.Size.controlLg)
                        .contentShape(Rectangle())
                    }
                    .accessibilityLabel(L10n.t("Agent"))
                    .accessibilityValue(agent.title)
                    .accessibilityIdentifier("install-agent-picker")
                }
                VStack(spacing: 0) {
                    HStack(spacing: 2) {
                        ForEach(Mode.allCases) { m in
                            Button { mode = m; copied = false } label: {
                                Text(m.title)
                                    .srFont(.monoBodyLoose)
                                    .lineLimit(1)
                                    .foregroundStyle(mode == m ? Color.sr.textPrimary : Color.sr.textTertiary)
                                    .padding(.horizontal, 10)
                                    .frame(minHeight: 32)
                                    .background(mode == m ? Color.sr.bgSubtle : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .frame(minHeight: SR.Size.controlLg)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityAddTraits(mode == m ? .isSelected : [])
                        }
                        Spacer(minLength: SR.Space.s8)
                        Button { copy(command) } label: {
                            HStack(spacing: 6) {
                                SRIcon(name: "teera-copy-01", size: 16)
                                Text(copied ? L10n.t("Copied") : L10n.t("Copy")).srFont(.bodySMMedium)
                            }
                            // Không cho chữ Copy xuống dòng khi ba nhãn chế độ chiếm chỗ.
                            .fixedSize()
                            .foregroundStyle(Color.sr.textInverse)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 32)
                            .background(Color.sr.textPrimary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .frame(minHeight: SR.Size.controlLg)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel(L10n.t("Copy install command"))
                        .accessibilityIdentifier("install-copy")
                    }
                    .padding(.horizontal, 6)
                    Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text("$").srFont(.monoBodyLoose).foregroundStyle(Color.sr.accentEmberText)
                            .accessibilityHidden(true)
                        Text(command)
                            .srFont(.monoBodyLoose)
                            .foregroundStyle(Color.sr.textPrimary)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("install-command")
                    }
                    .padding(14)
                }
                .background(Color.sr.bgCanvas, in: RoundedRectangle(cornerRadius: SR.Radius.lg, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: SR.Radius.lg, style: .continuous).strokeBorder(Color.sr.borderSubtle, lineWidth: 1))
                Text(note)
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
            }
        }
    }

    private func copy(_ command: String) {
        UIPasteboard.general.string = command
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { copied = true }
        UIAccessibility.post(notification: .announcement, argument: L10n.t("Copied. Paste it into your terminal."))
        Task {
            try? await Task.sleep(for: .seconds(SR.Motion.toastDuration))
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { copied = false }
        }
    }
}
