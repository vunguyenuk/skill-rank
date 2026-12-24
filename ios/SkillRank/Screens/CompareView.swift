import SwiftUI
import Charts

/// "Saved · Compare v2" (Figma trang 01, 24/12): hai skill đã lưu cho lời khuyên giống nhau.
/// Thẻ điểm hôm nay với thanh tỉ lệ, thẻ đối đầu từng chỉ số, biểu đồ điểm theo ngày từ history.json,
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
        ScrollView {
            VStack(alignment: .leading, spacing: SR.Space.s20) {
                BackButton(title: "Saved") { dismiss() }
                ScreenHeader(title: "Compare",
                             summary: "Both cover \(Overlap.list(shared)). Keep one so they don’t give clashing advice.")
                VStack(alignment: .leading, spacing: SR.Space.s16) {
                    scoreCard
                    headToHead
                    chartCard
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
        .srCard()
    }

    private func side(_ item: SavedSkill, board: BoardSkill?, isA: Bool) -> some View {
        let align: HorizontalAlignment = isA ? .leading : .trailing
        let dot = Circle().fill(isA ? Color.sr.accentEmber : Color.sr.textSecondary).frame(width: 6, height: 6)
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
                Text("Not on today’s board")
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
            out.append(Row(id: "gain", label: "Install growth today", a: a.gain, b: b.gain,
                           textA: signed(Int(a.gain)), textB: signed(Int(b.gain))))
        }
        if let ia = a.installs, let ib = b.installs {
            out.append(Row(id: "installs", label: "Total installs", a: Double(ia), b: Double(ib),
                           textA: ScoreText.grouped(ia), textB: ScoreText.grouped(ib)))
        }
        out.append(Row(id: "sources", label: "Listed in sources", a: Double(a.sources.count), b: Double(b.sources.count),
                       textA: "\(a.sources.count)", textB: "\(b.sources.count)"))
        if let ra = a.rankChange, let rb = b.rankChange {
            out.append(Row(id: "moved", label: "Places moved up", a: Double(ra), b: Double(rb),
                           textA: signed(ra), textB: signed(rb)))
        }
        if let wa = a.size?.words, let wb = b.size?.words {
            out.append(Row(id: "length", label: "Length when loaded", a: Double(wa), b: Double(wb),
                           textA: "\(ScoreText.grouped(wa)) words", textB: "\(ScoreText.grouped(wb)) words", scored: false))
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
                Text("HEAD TO HEAD")
                    .srFont(.monoLabel)
                    .foregroundStyle(Color.sr.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                ForEach(rows) { row in rowView(row) }
            }
            .padding(SR.Space.s16)
            .srCard()
        }
    }

    private func rowView(_ row: Row) -> some View {
        let aWins = !row.scored || row.a >= row.b
        let bWins = !row.scored || row.b >= row.a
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
            // Hai thanh 4pt tỏa ra hai phía từ giữa, dài theo tỉ lệ với số lớn hơn.
            HStack(spacing: 4) {
                bar(fraction: fa, color: Color.sr.accentEmber, strong: aWins, fromTrailing: true)
                bar(fraction: fb, color: Color.sr.chartSeries1, strong: bWins, fromTrailing: false)
            }
            .frame(height: 4)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.label): \(first.name) \(row.textA), \(second.name) \(row.textB)")
    }

    private func bar(fraction: Double, color: Color, strong: Bool, fromTrailing: Bool) -> some View {
        GeometryReader { g in
            ZStack(alignment: fromTrailing ? .trailing : .leading) {
                Capsule().fill(Color.sr.borderSubtle)
                Capsule().fill(color.opacity(strong ? 1 : 0.45))
                    .frame(width: g.size.width * fraction)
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

    @ViewBuilder
    private var chartCard: some View {
        let pts = points
        if !pts.isEmpty {
            VStack(alignment: .leading, spacing: SR.Space.s12) {
                Text("HOT SCORE PER DAY")
                    .srFont(.monoLabel)
                    .foregroundStyle(Color.sr.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                Chart(pts) { p in
                    LineMark(x: .value("Day", p.day, unit: .day), y: .value("Hot score", p.score))
                        .foregroundStyle(by: .value("Skill", p.name))
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    PointMark(x: .value("Day", p.day, unit: .day), y: .value("Hot score", p.score))
                        .foregroundStyle(by: .value("Skill", p.name))
                        .symbolSize(40)
                        .annotation(position: .top, spacing: 4) {
                            Text(String(format: "%.3f", p.score))
                                .srFont(.captionRegular)
                                .foregroundStyle(p.name == first.name ? Color.sr.accentEmberText : Color.sr.textSecondary)
                        }
                }
                .chartForegroundStyleScale([first.name: Color.sr.accentEmber, second.name: Color.sr.chartSeries1])
                .chartLegend(.hidden)
                .chartYScale(domain: .automatic(includesZero: false))
                .chartYAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine().foregroundStyle(Color.sr.borderSubtle)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day(), centered: false)
                            .foregroundStyle(Color.sr.textSecondary)
                    }
                }
                .frame(height: 160)
                .accessibilityLabel("Hot score per day")
                HStack(spacing: SR.Space.s16) {
                    legend(first.name, Color.sr.accentEmber)
                    legend(second.name, Color.sr.chartSeries1)
                }
            }
            .padding(SR.Space.s16)
            .srCard()
        }
    }

    private func legend(_ name: String, _ color: Color) -> some View {
        HStack(spacing: SR.Space.s6) {
            Circle().fill(color).frame(width: 6, height: 6)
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
            Text("Keep \(item.name)")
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
        .accessibilityHint("Removes \(drop.name) from Saved")
    }
}

/// "Compare hint" trong tab Saved: hai skill cho lời khuyên giống nhau và nút "Compare the Two".
struct CompareHint: View {
    let first: SavedSkill
    let second: SavedSkill
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s12) {
            Text("\(first.name) and \(second.name) give similar advice.")
                .srFont(.bodyMD)
                .foregroundStyle(Color.sr.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            SRButton(title: "Compare the Two", icon: "teera-git-compare", style: .secondary, action: action)
        }
        .padding(SR.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .srCard()
    }
}
