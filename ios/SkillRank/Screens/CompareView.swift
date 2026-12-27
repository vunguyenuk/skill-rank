import SwiftUI

/// "Saved · Compare" bản 3 (Figma trang 01, node 347:8992, 25/12): hai skill đã lưu cho lời khuyên giống nhau.
/// Ba thẻ nổi: điểm hôm nay với thanh tỉ lệ, đối đầu từng chỉ số với thanh tỏa từ giữa, cột điểm theo ngày từ history.json,
/// và hai nút Keep. Mọi số lấy đúng từ bảng; thiếu số ở một bên thì ẩn hàng đó, không đoán.
struct CompareView: View {
    let first: SavedSkill
    let second: SavedSkill
    let shared: [String]
    let onKeep: (_ keep: SavedSkill, _ drop: SavedSkill) -> Void

    @Environment(BoardStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    /// Ngày đổi công thức điểm: biểu đồ chỉ dùng các ngày từ đây.
    private let scoreFormulaSince = "2026-12-23"

    private var a: BoardSkill? { store.board?.skills.first { $0.key == first.key } }
    private var b: BoardSkill? { store.board?.skills.first { $0.key == second.key } }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: SR.Space.s20) {
                    BackButton(title: L10n.t("Saved")) { dismiss() }
                    ScreenHeader(title: L10n.t("Compare"),
                                 summary: L10n.choose("Both cover \(Overlap.list(shared)). Keep one so they don’t give clashing advice.", "Cả hai đề cập \(Overlap.list(shared)). Giữ một skill để tránh hướng dẫn mâu thuẫn."))
                    VStack(alignment: .leading, spacing: SR.Space.s16) {
                        scoreCard
                        headToHead
                        chartCard.id("compare-history-chart")
                        keepButtons
                    }
                }
                .padding(.horizontal, SR.Space.s20)
                .padding(.top, SR.Space.s8)
                .padding(.bottom, SR.Space.s20)
            }
            .background(Color.sr.bgCanvas)
            .toolbar(.hidden, for: .navigationBar)
            .task { await store.loadHistoryIfNeeded() }
            // Wait for actual history-driven content rather than anchoring an empty chart.
            // This affects only the explicit simulator smoke capture launch.
            .onChange(of: days.count, initial: true) { _, count in
                guard count > 0, ProcessInfo.processInfo.arguments.contains("-ci-compare-bottom") else { return }
                Task { @MainActor in
                    // Give SwiftUI a layout pass after the history data changes.
                    do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
                    proxy.scrollTo("compare-history-chart", anchor: .top)
                }
            }
        }
    }

    // MARK: - Thẻ điểm hôm nay

    private var scoreCard: some View {
        VStack(alignment: .leading, spacing: SR.Space.s16) {
            HStack(alignment: .top, spacing: SR.Space.s12) {
                side(first, board: a, isA: true)
                side(second, board: b, isA: false)
            }
            if let sa = a?.score, let sb = b?.score, sa + sb > 0 {
                GeometryReader { g in
                    let w = max(0, g.size.width - 4)
                    HStack(spacing: 4) {
                        Capsule().fill(Color.sr.accentEmber).frame(width: w * sa / (sa + sb))
                        Capsule().fill(Color.sr.textTertiary).frame(width: w * sb / (sa + sb))
                    }
                }
                .frame(height: 6)
                .accessibilityHidden(true)
            }
        }
        .padding(SR.Space.s16)
        .srOverlayCard()
    }

    private func side(_ item: SavedSkill, board: BoardSkill?, isA: Bool) -> some View {
        let align: HorizontalAlignment = isA ? .leading : .trailing
        let dot = Circle().fill(isA ? Color.sr.accentEmber : Color.sr.textSecondary).frame(width: 8, height: 8)
        return VStack(alignment: align, spacing: SR.Space.s4) {
            HStack(spacing: SR.Space.s6) {
                if isA { dot }
                Text(item.name)
                    .srFont(.labelMD)
                    .foregroundStyle(Color.sr.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if !isA { dot }
            }
            Text(metaLine(item, board: board))
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textSecondary)
                .lineLimit(1)
            if let score = board?.score {
                Text(ScoreText.number(score, places: 3))
                    .srFont(.headingH3)
                    .foregroundStyle(isA ? Color.sr.accentEmberText : Color.sr.textSecondary)
                    .monospacedDigit()
            } else {
                Text(L10n.t("Not on today’s board"))
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textTertiary)
                    .frame(minHeight: 32)
            }
        }
        .frame(maxWidth: .infinity, alignment: isA ? .leading : .trailing)
        .accessibilityElement(children: .combine)
    }

    private func metaLine(_ item: SavedSkill, board: BoardSkill?) -> String {
        let publisher = board?.publisher ?? item.publisher
        let rank = board.map { "#\($0.rank)" }
        return [publisher, rank].compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: - Đối đầu

    private struct Row: Identifiable {
        let id: String
        let label: String
        let a: Double
        let b: Double
        let textA: String
        let textB: String
        /// Độ dài skill không tính thắng thua.
        var scored = true
    }

    private var rows: [Row] {
        guard let a, let b else { return [] }
        var out: [Row] = []
        if a.gainBasis != "none", b.gainBasis != "none" {
            out.append(Row(id: "gain", label: L10n.t("Install growth today"), a: a.gain, b: b.gain,
                           textA: signed(Int(a.gain)), textB: signed(Int(b.gain))))
        }
        if let ia = a.installs, let ib = b.installs {
            out.append(Row(id: "installs", label: L10n.t("Total installs"), a: Double(ia), b: Double(ib),
                           textA: ScoreText.grouped(ia), textB: ScoreText.grouped(ib)))
        }
        out.append(Row(id: "sources", label: L10n.t("Listed in sources"), a: Double(a.sources.count), b: Double(b.sources.count),
                       textA: "\(a.sources.count)", textB: "\(b.sources.count)"))
        if let ra = a.rankChange, let rb = b.rankChange {
            out.append(Row(id: "moved", label: L10n.t("Places moved up"), a: Double(ra), b: Double(rb),
                           textA: signed(ra), textB: signed(rb)))
        }
        if let wa = a.size?.words, let wb = b.size?.words {
            out.append(Row(id: "length", label: L10n.t("Length when loaded"), a: Double(wa), b: Double(wb),
                           textA: L10n.choose("\(ScoreText.grouped(wa)) words", "\(ScoreText.grouped(wa)) từ"), textB: L10n.choose("\(ScoreText.grouped(wb)) words", "\(ScoreText.grouped(wb)) từ"), scored: false))
        }
        return out
    }

    private func signed(_ n: Int) -> String {
        n > 0 ? "+\(ScoreText.grouped(n))" : n < 0 ? "−\(ScoreText.grouped(-n))" : "0"
    }

    @ViewBuilder
    private var headToHead: some View {
        let rows = self.rows
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: SR.Space.s16) {
                Text(L10n.t("HEAD TO HEAD"))
                    .srFont(.monoLabel)
                    .foregroundStyle(Color.sr.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                ForEach(rows) { row in rowView(row) }
            }
            .padding(SR.Space.s16)
            .srOverlayCard()
        }
    }

    private func rowView(_ row: Row) -> some View {
        let aWins = row.scored && row.a >= row.b
        let bWins = row.scored && row.b >= row.a
        let top = max(max(row.a, row.b), 0)
        let fa = top > 0 ? max(row.a, 0) / top : 0
        let fb = top > 0 ? max(row.b, 0) / top : 0
        return VStack(spacing: SR.Space.s6) {
            HStack(alignment: .firstTextBaseline, spacing: SR.Space.s8) {
                Text(row.textA)
                    .srFont(.labelMD)
                    .foregroundStyle(aWins ? Color.sr.textPrimary : Color.sr.textSecondary)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(row.label)
                    .srFont(.captionRegular)
                    .foregroundStyle(Color.sr.textSecondary)
                    .lineLimit(1)
                    .fixedSize()
                Text(row.textB)
                    .srFont(.labelMD)
                    .foregroundStyle(bWins ? Color.sr.textPrimary : Color.sr.textSecondary)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            // Hai thanh 4pt tỏa ra từ trục giữa (khe 2pt): trái dài sang trái, phải dài sang phải,
            // theo tỉ lệ với số lớn hơn của hàng. Bên thắng màu chữ chính, bên kia xám; hàng độ dài xám cả hai.
            HStack(spacing: SR.Space.s2) {
                halfBar(fraction: fa, color: aWins ? Color.sr.textPrimary : Color.sr.textTertiary, growsLeft: true)
                halfBar(fraction: fb, color: bWins ? Color.sr.textPrimary : Color.sr.textTertiary, growsLeft: false)
            }
            .frame(height: 4)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.label): \(first.name) \(row.textA), \(second.name) \(row.textB)")
    }

    /// Nửa thanh: bo 2 ở đầu ngoài, vuông ở phía trục giữa.
    private func halfBar(fraction: Double, color: Color, growsLeft: Bool) -> some View {
        let outer: CGFloat = 2
        let shape = UnevenRoundedRectangle(topLeadingRadius: growsLeft ? outer : 0,
                                           bottomLeadingRadius: growsLeft ? outer : 0,
                                           bottomTrailingRadius: growsLeft ? 0 : outer,
                                           topTrailingRadius: growsLeft ? 0 : outer,
                                           style: .continuous)
        return GeometryReader { g in
            ZStack(alignment: growsLeft ? .trailing : .leading) {
                shape.fill(Color.sr.borderSubtle)
                shape.fill(color).frame(width: g.size.width * fraction)
            }
        }
    }

    // MARK: - Điểm theo ngày

    private struct Point: Identifiable {
        let name: String
        let day: Date
        let score: Double
        var id: String { "\(name)-\(day.timeIntervalSince1970)" }
    }

    private var points: [Point] {
        guard let h = store.historyForBoard else { return [] }
        let parse = DateFormatter()
        parse.locale = Locale(identifier: "en_US_POSIX")
        parse.timeZone = .gmt
        parse.dateFormat = "yyyy-MM-dd"
        var out: [Point] = []
        for item in [first, second] {
            for (day, p) in (h.skills[item.key] ?? [:]) where day >= scoreFormulaSince {
                if let d = parse.date(from: day) { out.append(Point(name: item.name, day: d, score: p.score)) }
            }
        }
        return out.sorted { $0.day < $1.day }
    }

    private struct Day: Identifiable {
        let id: Date
        let a: Double?
        let b: Double?
    }

    /// Bảy ngày gần nhất có điểm (từ ngày đổi công thức), mỗi ngày một cặp cột.
    private var days: [Day] {
        let pts = points
        let byDay = Dictionary(grouping: pts, by: \.day)
        return byDay.keys.sorted().suffix(7).map { d in
            let list = byDay[d] ?? []
            return Day(id: d,
                       a: list.first { $0.name == first.name }?.score,
                       b: list.first { $0.name == second.name }?.score)
        }
    }

    private static var dayLabel: DateFormatter {
        let f = DateFormatter()
        f.locale = L10n.locale
        f.timeZone = .gmt
        f.setLocalizedDateFormatFromTemplate("MMMd")
        return f
    }

    @ViewBuilder
    private var chartCard: some View {
        let days = self.days
        if !days.isEmpty {
            let values = days.flatMap { [$0.a, $0.b] }.compactMap { $0 }
            let lo = values.min() ?? 0
            let hi = values.max() ?? 0
            VStack(alignment: .leading, spacing: SR.Space.s16) {
                Text(L10n.t("HOT SCORE PER DAY"))
                    .srFont(.titleMD)
                    .foregroundStyle(Color.sr.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(L10n.choose(days.count == 1 ? "1 day of history" : "\(days.count) days of history",
                                 "\(days.count) ngày có lịch sử"))
                    .srFont(.bodyMD)
                    .foregroundStyle(Color.sr.textSecondary)
                HStack(alignment: .bottom, spacing: days.count > 3 ? SR.Space.s8 : 24) {
                    ForEach(days) { day in
                        VStack(spacing: SR.Space.s8) {
                            HStack(alignment: .bottom, spacing: SR.Space.s6) {
                                column(day.a, lo: lo, hi: hi, color: Color.sr.accentEmber, label: Color.sr.accentEmberText)
                                column(day.b, lo: lo, hi: hi, color: Color.sr.textTertiary, label: Color.sr.textSecondary)
                            }
                            Text(Self.dayLabel.string(from: day.id))
                                .srFont(.captionRegular)
                                .foregroundStyle(Color.sr.textTertiary)
                                .lineLimit(1)
                                .fixedSize()
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(dayAccessibility(day))
                    }
                }
                .frame(maxWidth: .infinity)
                HStack(spacing: SR.Space.s16) {
                    legend(first.name, Color.sr.accentEmber)
                    legend(second.name, Color.sr.textTertiary)
                }
            }
            .padding(SR.Space.s16)
            .srOverlayCard()
        }
    }

    /// Cột cao nhất 151pt như bản Figma. Đáy cột không phải số 0: điểm hai skill gần nhau nên
    /// chiều cao tính từ (thấp nhất − khoảng chênh), cột thấp nhất cao khoảng một nửa cột cao nhất.
    /// Số in trên đầu cột là điểm thật.
    private func column(_ value: Double?, lo: Double, hi: Double, color: Color, label: Color) -> some View {
        let maxH: CGFloat = 151
        let base = hi > lo ? lo - (hi - lo) : lo - 1
        let h: CGFloat = value.map { v in maxH * CGFloat((v - base) / max(hi - base, 0.0001)) } ?? 0
        return VStack(spacing: SR.Space.s6) {
            if let value {
                Text(ScoreText.number(value, places: 3))
                    .srFont(.captionRegular)
                    .foregroundStyle(label)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                UnevenRoundedRectangle(topLeadingRadius: SR.Radius.sm, bottomLeadingRadius: 0,
                                       bottomTrailingRadius: 0, topTrailingRadius: SR.Radius.sm,
                                       style: .continuous)
                    .fill(color)
                    .frame(height: max(h, 4))
            }
        }
        .frame(maxWidth: 44)
    }

    private func dayAccessibility(_ day: Day) -> String {
        let date = Self.dayLabel.string(from: day.id)
        let a = day.a.map { "\(first.name) \(ScoreText.number($0, places: 3))" } ?? L10n.choose("\(first.name) not on the board", "\(first.name) không có trong bảng")
        let b = day.b.map { "\(second.name) \(ScoreText.number($0, places: 3))" } ?? L10n.choose("\(second.name) not on the board", "\(second.name) không có trong bảng")
        return "\(date): \(a), \(b)"
    }

    private func legend(_ name: String, _ color: Color) -> some View {
        HStack(spacing: SR.Space.s6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(name)
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    // MARK: - Giữ một skill

    private var keepButtons: some View {
        HStack(spacing: SR.Space.s12) {
            keepButton(first, drop: second)
            keepButton(second, drop: first)
        }
    }

    private func keepButton(_ item: SavedSkill, drop: SavedSkill) -> some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            onKeep(item, drop)
            dismiss()
        } label: {
            Text(L10n.choose("Keep \(item.name)", "Giữ \(item.name)"))
                .srFont(.bodySMMedium)
                .foregroundStyle(Color.sr.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.horizontal, SR.Space.s12)
                .frame(maxWidth: .infinity, minHeight: SR.Size.controlLg)
                .background(Color.sr.actionSecondaryBg, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.sr.borderDefault, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .accessibilityHint(L10n.choose("Removes \(drop.name) from Saved", "Xóa \(drop.name) khỏi Đã lưu"))
    }
}

/// "Compare hint" trong tab Saved: hai skill cho lời khuyên giống nhau và nút "Compare the Two".
struct CompareHint: View {
    let first: SavedSkill
    let second: SavedSkill
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s12) {
            Text(L10n.choose("\(first.name) and \(second.name) give similar advice.", "\(first.name) và \(second.name) có hướng dẫn tương tự."))
                .srFont(.bodyMD)
                .foregroundStyle(Color.sr.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            SRButton(title: L10n.t("Compare the Two"), icon: "teera-git-compare", style: .secondary, action: action)
        }
        .padding(SR.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .srCard()
    }
}
