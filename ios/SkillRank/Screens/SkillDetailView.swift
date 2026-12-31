import SwiftUI
import UIKit

/// Màn chi tiết skill (bước B2), mở dạng sheet từ Today. Theo khung "Skill detail" trên Figma 22/12.
/// Mọi số lấy thẳng từ latest.json của bộ gom; số nào bộ gom chưa có thì ghi "—".
struct SkillDetailView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    let skill: BoardSkill
    let board: Board

    @Environment(BoardStore.self) private var store
    @Environment(SavedSkills.self) private var saved
    @Environment(\.dismiss) private var dismiss
    @State private var copied: Prompt?
    @State private var toast: String?
    @State private var shareImage: Image?

    enum Prompt { case install, remove }

    // Nếu bảng cập nhật khi sheet đang mở, chặn copy từ snapshot cũ đã có cảnh báo.
    private var currentNotice: SafetyNotice? {
        (store.board ?? board).safetyNotice(for: skill.key)
    }

    private var currentSkill: BoardSkill? {
        if let current = store.board { return current.skills.first { $0.key == skill.key } }
        return skill
    }

    private var currentSafetyUnknown: Bool {
        currentSkill == nil || currentSkill?.isUnchecked == true
    }

    private var installBlocked: Bool {
        currentNotice != nil || (currentSkill ?? skill)
            .audit?.results.contains { ["warn", "fail"].contains($0.status.lowercased()) } == true
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SR.Space.s20) {
                titleBlock
                StatsStrip(stats: stripStats)
                if installBlocked {
                    SRBanner(message: L10n.t("A safety check reported Warn or Fail. The install command is unavailable. Review the latest check before use."),
                             tone: .warning)
                } else if currentSafetyUnknown {
                    SRBanner(message: L10n.t("Not fully safety-checked. SkillRank has no current result showing all three required checks passed."),
                             tone: .warning)
                }
                if store.isStale || store.isOffline {
                    SRBanner(message: L10n.choose("Showing cached checks. Safety status may have changed since this board.", "Đang hiển thị kết quả đã lưu. Trạng thái an toàn có thể đã thay đổi kể từ bảng này."), tone: .warning)
                }
                DetailPanel {
                    SectionTitle(title: L10n.t("Before you install"))
                    if let audit = currentNotice?.audit ?? currentSkill?.audit {
                        SafetyChecks(audit: audit, showsDivider: false)
                    } else {
                        Text(L10n.t("Not checked yet"))
                            .srFont(.bodySM)
                            .foregroundStyle(Color.sr.textSecondary)
                    }
                }
                if let facts = (currentSkill ?? skill).skillFile { InstallChecksCard(facts: facts) }
                whyItsHot
                UsageCard(skill: currentSkill ?? skill, board: store.board ?? board, days: rankDays)
                QuickStatsCard(skill: currentSkill ?? skill)
                if !installBlocked { InstallCard(skill: currentSkill ?? skill) }
                PromptBlock(title: L10n.t("Remove · Claude or Codex"), prompt: removePrompt,
                            copied: copied == .remove) { copy(.remove) }
                Text(L10n.t("SkillRank never installs anything. You copy the command and run it yourself."))
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textTertiary)
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.bottom, SR.Space.s20)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) { sheetHeader }
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
        .overlay(alignment: .bottom) {
            if let toast {
                SRToast(message: toast, actionTitle: L10n.t("Undo")) { toggleSave(showToast: false) }
                    .padding(.horizontal, SR.Space.s20)
                    .padding(.bottom, 104)
                    .transition(reduceMotion ? .opacity : .offset(y: 8).combined(with: .opacity))
            }
        }
        .background(Color.sr.bgRaised)
        // Lịch sử 30 ngày chỉ tải khi có người mở trang chi tiết, mỗi ngày một lần.
        .task(id: store.board?.revision) { await store.loadHistoryIfNeeded() }
        .task(id: board.date) { shareImage = ShareCard.image(skill: skill, boardDate: board.date) }
    }

    // MARK: - Phần trên cùng

    /// "SkillRank/Sheet Header": thanh kéo 36×5 và nút Done.
    private var sheetHeader: some View {
        ZStack(alignment: .top) {
            Capsule().fill(Color.sr.borderStrong).frame(width: 36, height: 5).padding(.top, 6)
                .accessibilityHidden(true)
            HStack {
                // Ảnh chia sẻ dựng sẵn khi mở trang (ShareCard), gửi qua bảng chia sẻ của iPhone.
                if let shareImage {
                    ShareLink(item: shareImage,
                              preview: SharePreview(L10n.choose("\(skill.name) on SkillRank", "\(skill.name) trên SkillRank"), image: shareImage)) {
                        Text(L10n.t("Share"))
                            .srFont(.labelMD)
                            .foregroundStyle(Color.sr.textPrimary)
                            .padding(.horizontal, SR.Space.s20)
                            .frame(minHeight: SR.Size.controlLg)
                    }
                    .accessibilityHint(L10n.choose("Shares an image with \(skill.name)’s hot score and rank", "Chia sẻ ảnh điểm xu hướng và thứ hạng của \(skill.name)"))
                }
                Spacer()
                Button(L10n.t("Done")) { dismiss() }
                    .srFont(.labelMD)
                    .foregroundStyle(Color.sr.textPrimary)
                    .padding(.horizontal, SR.Space.s20)
                    .frame(minHeight: SR.Size.controlLg)
            }
        }
        .frame(minHeight: 44)
        .frame(maxWidth: .infinity)
        .background(Color.sr.bgRaised)
    }

    /// "SkillRank/Skill Title": tên 24 SemiBold, dòng người đăng 14.
    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: SR.Space.s8) {
            Text(skill.name)
                .srFont(.headingH3)
                .foregroundStyle(Color.sr.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(publisherLine)
                .lineLimit(1)
                .truncationMode(.middle)
                .srFont(.bodyMD)
                .foregroundStyle(Color.sr.textSecondary)
            // Mô tả lấy từ chính SKILL.md (bộ gom); không có thì không hiện.
            if let description = skill.description, !description.isEmpty {
                Text(description)
                    .srFont(.bodyLG)
                    .foregroundStyle(Color.sr.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, SR.Space.s12)
            }
        }
    }

    private var whyItsHot: some View {
        DetailPanel(glow: true, pixels: !skill.isUnchecked && !installBlocked) {
            SectionTitle(title: L10n.t("Why it’s hot"))
            VStack(alignment: .leading, spacing: SR.Space.s4) {
                Text(L10n.choose("HOT SCORE · \(board.date)", "ĐIỂM XU HƯỚNG · \(board.date)"))
                    .srFont(.monoLabel)
                    .foregroundStyle(Color.sr.textSecondary)
                Text(ScoreText.number(skill.score, places: 3))
                    .srFont(.numberHero)
                    .foregroundStyle(Color.sr.textPrimary)
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            ScoreBreakdown(skill: skill, board: board)
            Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
            DailyChart(series: chart.series, dates: chart.dates, subtitle: chart.subtitle, note: chart.note)
        }
    }

    /// Ngày đổi công thức điểm. Điểm trước ngày này tính theo công thức cũ nên không đưa lên biểu đồ.
    static let scoreFormulaSince = "2026-12-23"

    /// Có history.json của bộ gom thì dùng nó: số ngày skill có trên bảng trong 30 ngày, từ 23/12.
    /// Chưa có thì dùng các bảng máy này đã tải, và nói rõ là "trên máy này".
    private var chart: (series: [Double?], dates: [String], subtitle: String, note: String?) {
        let dates = ScoreHistory.dates(endingAt: board.date)
        // Khung 30 ngày còn chạm tới trước 23/12 thì bỏ các ngày đó và ghi chú dưới biểu đồ.
        let cutsOld = dates.contains { $0 < Self.scoreFormulaSince }
        let note = cutsOld ? L10n.t("Scores before Dec 23 used an older formula, so they are left out.") : nil
        let series: [Double?]
        let onThisPhone: Bool
        if let history = store.historyForBoard {
            let points = history.skills[skill.key] ?? [:]
            series = dates.map { $0 >= Self.scoreFormulaSince ? points[$0]?.score : nil }
            onThisPhone = false
        } else {
            let local = store.history.series(for: skill.key, endingAt: board.date)
            series = zip(dates, local).map { $0 >= Self.scoreFormulaSince ? $1 : nil }
            onThisPhone = true
        }
        let days = series.compactMap { $0 }.count
        return (series, dates, Self.chartSubtitle(days: days, onThisPhone: onThisPhone, hasNote: note != nil), note)
    }

    /// Hạng 9 ngày gần nhất từ history.json của bộ gom. Chưa có history.json thì không hiện thẻ.
    /// Mọi ngày history.json có (tối đa 30), mỗi ngày một hạng hoặc nil. Chưa có history.json thì rỗng.
    private var rankDays: [RankDay] {
        guard let history = store.historyForBoard else { return [] }
        let points = history.skills[skill.key] ?? [:]
        let window = Set(ScoreHistory.dates(endingAt: board.date))
        let dates = history.days.filter { window.contains($0) }.sorted()
        let days = dates.map { RankDay(date: $0, rank: points[$0]?.rank) }
        return days.contains { $0.rank != nil } ? days : []
    }

    /// Dòng phụ của thẻ "Hot score per day" (Figma Daily Chart). Khi đã có dòng ghi chú về công thức cũ
    /// thì chỉ nói số ngày, như biến thể Under 7 Days.
    static func chartSubtitle(days: Int, onThisPhone: Bool, hasNote: Bool = false) -> String {
        if days >= ScoreHistory.window { return L10n.t("Last 30 days") }
        let count = L10n.choose("\(days) day\(days == 1 ? "" : "s")", "\(days) ngày")
        let base = onThisPhone ? L10n.choose("Scores from \(count) on this phone", "Điểm trong \(count) trên máy này") : L10n.choose("On the board for \(count)", "Có mặt trong bảng \(count)")
        return days < 7 && !hasNote ? L10n.choose("\(base) · fills in as days are added", "\(base) · thêm dữ liệu theo ngày") : base
    }

    @ViewBuilder
    private var growthBadge: some View {
        if skill.gainBasis == "none" {
            SRBadge(label: L10n.t("Not enough data"), tone: .neutral, showsDot: false)
        } else if skill.gain > 0 {
            SRBadge(label: L10n.choose("+\(ScoreText.grouped(Int(skill.gain))) since yesterday", "+\(ScoreText.grouped(Int(skill.gain))) so với hôm qua"), tone: .success)
        } else {
            SRBadge(label: L10n.t("No growth since yesterday"), tone: .neutral, showsDot: false)
        }
    }

    // MARK: - Số và câu lệnh

    /// "Stats strip" (Figma): chữ khi nạp, tổng lượt cài, sao GitHub, PR 7 ngày. Số nào bộ gom không có thì bỏ.
    private var stripStats: [(value: String, label: String)] {
        var out: [(value: String, label: String)] = []
        if let size = skill.size { out.append((ScoreText.grouped(size.words), L10n.t("words"))) }
        if let installs = skill.installs { out.append((ScoreText.grouped(installs), L10n.t("installs"))) }
        if let stars = skill.stars { out.append((ScoreText.grouped(stars), L10n.t("GitHub stars"))) }
        out.append((ScoreText.grouped(skill.prs7d), L10n.t("PRs, 7 days")))
        return out
    }

    private var stats: [(icon: String, value: String, label: String, isEmpty: Bool)] {
        [
            // Bộ gom chưa đo độ dài skill khi nạp, nên để trống, không ước tính.
            ("teera-file-01", skill.size.map { L10n.choose("\(ScoreText.grouped($0.words)) words", "\(ScoreText.grouped($0.words)) từ") } ?? "—", L10n.t("Length when loaded"), skill.size == nil),
            ("teera-download-04", skill.installs.map(ScoreText.grouped) ?? "—", L10n.t("Total installs"), skill.installs == nil),
            ("teera-github-fill", skill.stars.map(ScoreText.grouped) ?? "—", L10n.t("GitHub stars"), skill.stars == nil),
            ("teera-git-compare", ScoreText.grouped(skill.prs7d), L10n.t("Pull requests, last 7 days"), false),
        ]
    }

    private var bareURL: String {
        skill.url.replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: "")
    }

    /// Như Figma: chỉ tên kho (anthropics/skills), một dòng. Không có kho thì dùng địa chỉ trang skill.
    private var publisherLine: String {
        guard let repo = skill.repo else { return bareURL }
        let owner = repo.split(separator: "/").first.map(String.init) ?? repo
        return L10n.choose("by \(owner) · github.com/\(repo)", "của \(owner) · github.com/\(repo)")
    }

    private var installPrompt: String { "Install the \(skill.name) skill from \(bareURL)" }
    private var removePrompt: String { "Remove the \(skill.name) skill and delete its folder" }

    // MARK: - Thanh nút dưới

    /// "SkillRank/Action Bar · Primary and Secondary": đệm 12/20/34/20, viền trên subtle.
    private var actionBar: some View {
        HStack(spacing: SR.Space.s8) {
            // Figma 31/12: thanh dưới chỉ còn một nút lưu; lệnh cài nằm trong thẻ "Install it yourself".
            SRButton(title: saved.contains(skill.key) ? L10n.t("Saved") : L10n.t("Save skill"),
                     icon: saved.contains(skill.key) ? "teera-library-solid" : "teera-library",
                     style: .secondary, fullWidth: true) { toggleSave(showToast: true) }
                .accessibilityInputLabels([saved.contains(skill.key) ? L10n.t("Saved") : L10n.t("Save skill"),
                                           L10n.t("Save"), L10n.choose("Bookmark", "Đánh dấu")])
        }
        .padding(.horizontal, SR.Space.s20)
        .padding(.top, SR.Space.s12)
        .padding(.bottom, SR.Space.s12)
        .background(alignment: .top) {
            Color.sr.bgRaised
                .overlay(alignment: .top) { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1) }
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func copy(_ prompt: Prompt) {
        guard prompt != .install || !installBlocked else { return }
        UIPasteboard.general.string = prompt == .install ? installPrompt : removePrompt
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { copied = prompt }
        UIAccessibility.post(notification: .announcement, argument: L10n.t("Copied. Paste it into Claude or Codex."))
        Task {
            try? await Task.sleep(for: .seconds(SR.Motion.toastDuration))
            if copied == prompt { withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { copied = nil } }
        }
    }

    private func toggleSave(showToast: Bool) {
        let wasSaved = saved.contains(skill.key)
        saved.toggle(skill)
        UISelectionFeedbackGenerator().selectionChanged()
        guard showToast else { withAnimation(reduceMotion ? nil : .default) { toast = nil }; return }
        let message = wasSaved ? L10n.choose("Removed \(skill.name)", "Đã xóa \(skill.name)") : L10n.choose("Saved \(skill.name)", "Đã lưu \(skill.name)")
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { toast = message }
        UIAccessibility.post(notification: .announcement,
                             argument: L10n.choose("\(message). Undo available.", "\(message). Có thể hoàn tác."))
        // VoiceOver bật thì giữ nút Undo tới khi người dùng đóng trang, như màn Saved.
        guard !voiceOverEnabled else { return }
        Task {
            try? await Task.sleep(for: .seconds(SR.Motion.undoToastDuration))
            if toast == message { withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { toast = nil } }
        }
    }
}

/// Chữ và số của phần điểm. Điểm theo src/score.ts:
/// log(1 + mức tăng) + 0.5·log(1 + thảo luận) + số ngày có PR trong 7 ngày / 7 + 0.25·(số nguồn − 1).
enum ScoreText {
    static func grouped(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "en_US")
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
    }

    /// Bỏ số 0 thừa sau dấu chấm: 2.000 → 2, 1.250 → 1.25.
    static func number(_ x: Double, places: Int = 2) -> String {
        var s = String(format: "%.\(places)f", x)
        while s.contains(".") && (s.hasSuffix("0") || s.hasSuffix(".")) { s.removeLast() }
        return s
    }

    /// Lý do điểm cao, bằng chữ thường cho người mới: chỉ các số đếm được, không đưa công thức ra.
    static func note(for skill: BoardSkill, board: Board) -> String {
        var parts: [String] = []
        if skill.sources.count > 1 {
            parts.append(L10n.choose("Listed on \(skill.sources.count) sources", "Xuất hiện ở \(skill.sources.count) nguồn"))
        }
        if skill.gainBasis != "none" && skill.gain > 0 {
            parts.append(L10n.choose("\(grouped(Int(skill.gain))) new installs since yesterday", "\(grouped(Int(skill.gain))) lượt cài mới từ hôm qua"))
        }
        if skill.prDays7d > 0 {
            let days = skill.prDays7d == 7 ? L10n.t("all of the last 7 days") : L10n.choose("\(skill.prDays7d) of the last 7 days", "\(skill.prDays7d) trong 7 ngày vừa qua")
            parts.append(L10n.choose("pull requests on \(days)", "pull request trong \(days)"))
        }
        if skill.discussion > 0 {
            parts.append(L10n.t("talked about online"))
        }
        var text: String
        switch parts.count {
        case 0: text = L10n.t("No growth, discussion or pull requests yet.")
        case 1: text = parts[0].prefix(1).uppercased() + parts[0].dropFirst() + "."
        default:
            let head = parts.dropLast().joined(separator: ", ")
            text = head.prefix(1).uppercased() + head.dropFirst() + L10n.t(", with ") + parts.last! + "."
        }
        if skill.gainBasis == "none" {
            if board.firstDay, let next = nextDay(after: board.date) {
                text += L10n.choose(" Install growth counts from \(next).", " Tăng lượt cài tính từ \(next).")
            } else {
                text += L10n.t(" Install growth counts once there is an earlier day to compare.")
            }
        }
        return text
    }

    private static func nextDay(after date: String) -> String? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .gmt
        guard let d = SRDate.boardDay(date), let next = cal.date(byAdding: .day, value: 1, to: d) else { return nil }
        return SRDate.shortDay(next)
    }
}
