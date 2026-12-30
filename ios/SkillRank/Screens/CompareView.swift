import SwiftUI

/// "Saved · Compare" bản 3 (Figma trang 01, node 347:8992, 25/12): hai skill đã lưu cho lời khuyên giống nhau.
/// Ba thẻ nổi: điểm hôm nay với thanh tỉ lệ, tick meter từng chỉ số, hai đường lịch sử từ history.json,
/// và hai nút Keep. Mọi số lấy đúng từ bảng; thiếu số ở một bên thì ẩn hàng đó, không đoán.
struct CompareView: View {
    let first: SavedSkill
    let second: SavedSkill
    let shared: [String]
    let onKeep: (_ keep: SavedSkill, _ drop: SavedSkill) -> Void

    @Environment(BoardStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .caption) private var tickHeight: CGFloat = 16
    @State private var scrollPosition = ScrollPosition(idType: String.self)

    /// Ngày đổi công thức điểm: biểu đồ chỉ dùng các ngày từ đây.
    private let scoreFormulaSince = "2026-12-23"

    private var a: BoardSkill? { store.board?.skills.first { $0.key == first.key } }
    private var b: BoardSkill? { store.board?.skills.first { $0.key == second.key } }

    var body: some View {
        SRTabScrollViewport {
            ScrollView {
                // This is a finite set of cards. Keep the same native text
                // identities mounted through Dynamic Type reflow instead of
                // recycling the lower chart and Keep controls.
                VStack(alignment: .leading, spacing: SR.Space.s16) {
                    BackButton(title: L10n.t("Saved"), usesSemanticFont: true) { dismiss() }
                        .padding(.bottom, SR.Space.s4)
                        .id("compare-back")
                    ScreenHeader(title: L10n.t("Compare"),
                                 summary: shared.isEmpty ? L10n.choose("Review both skills before choosing what to keep.", "Xem cả hai skill trước khi chọn giữ lại.") : L10n.choose("Shared terms: \(Overlap.list(shared)). Compare both before deciding.", "Từ khóa chung: \(Overlap.list(shared)). So sánh trước khi quyết định."), usesSemanticFont: true)
                        .padding(.bottom, SR.Space.s4)
                        .accessibilityElement(children: .contain)
                        .id("compare-title")
                    scoreCard
                        .accessibilityElement(children: .contain)
                        .id("compare-score")
                    headToHead
                        .accessibilityElement(children: .contain)
                        .id("compare-metrics")
                    chartCard
                        .accessibilityElement(children: .contain)
                        .id("compare-history-chart")
                    keepButtons
                        .accessibilityElement(children: .contain)
                        .id("compare-keep")
                }
                .scrollTargetLayout()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, SR.Space.s8)
                .padding(.bottom, SR.Space.s20)
            }
            // Native content margins are outside the target layout, keeping
            // the same left/right card insets at every semantic scroll position.
            .contentMargins(.horizontal, SR.Space.s20, for: .scrollContent)
            // Retain a semantic reading position when font changes reflow the
            // content, instead of retaining an obsolete pixel offset.
            .scrollPosition($scrollPosition, anchor: .center)
        }
        // A solid top safe-area backdrop prevents scrolled score text from
        // overlapping the system status bar (observed in live run #65).
        // Keep the navigation control in the scroll content as in Figma.
        .safeAreaInset(edge: .top, spacing: 0) {
            Color.sr.bgCanvas
                .frame(height: 1)
                .background(Color.sr.bgCanvas, ignoresSafeAreaEdges: .top)
                .accessibilityHidden(true)
        }
        .background(Color.sr.bgCanvas)
        .toolbar(.hidden, for: .navigationBar)
        .task(id: store.board?.revision) { await store.loadHistoryIfNeeded() }
        // Wait for actual history-driven content rather than anchoring an empty chart.
        // This affects only the explicit simulator smoke capture launch.
        .onChange(of: days.count, initial: true) { _, count in
            guard count > 0, BoardStore.captureFlag("-ci-compare-bottom") else { return }
            Task { @MainActor in
                // Give SwiftUI a layout pass after the history data changes.
                do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
                scrollPosition.scrollTo(id: "compare-history-chart", anchor: .top)
            }
        }
    }

    // MARK: - Thẻ điểm hôm nay

    private var scoreCard: some View {
        VStack(alignment: .leading, spacing: SR.Space.s16) {
            let layout = dynamicTypeSize > .large
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: SR.Space.s12))
                : AnyLayout(HStackLayout(alignment: .top, spacing: SR.Space.s12))
            layout {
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
                    .srSemanticFont(.labelMD)
                    .accessibilityIdentifier(isA ? "compare-score-name-first" : "compare-score-name-second")
                    .foregroundStyle(Color.sr.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if !isA { dot }
            }
            Text(metaLine(item, board: board))
                .srSemanticFont(.captionRegular)
                .foregroundStyle(Color.sr.textSecondary)
            if let score = board?.score {
                Text(ScoreText.number(score, places: 3))
                    .srSemanticFont(.headingH3)
                    .foregroundStyle(isA ? Color.sr.accentEmberText : Color.sr.textSecondary)
                    .monospacedDigit()
            } else {
                Text(L10n.t("Not on today’s board"))
                    .srSemanticFont(.bodySM)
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
            VStack(alignment: .leading, spacing: SR.Space.s12) {
                SRViewportText(text: L10n.t("HEAD TO HEAD"), role: .section,
                               foreground: Color.sr.textSecondary, surface: Color.sr.bgHover,
                               identifier: "compare-metrics-title", isHeader: true)
                seriesLegend
                ForEach(rows) { row in rowView(row) }
            }
            .padding(SR.Space.s16)
            .srOverlayCard()
        }
    }

    private var seriesLegend: some View {
        let layout = dynamicTypeSize > .large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: SR.Space.s6))
            : AnyLayout(HStackLayout(alignment: .top, spacing: SR.Space.s16))
        return layout {
            legend(first.name, Color.sr.accentEmber)
                .accessibilityIdentifier("compare-legend-first")
            legend(second.name, Color.sr.chartSeries1)
                .accessibilityIdentifier("compare-legend-second")
        }
    }

    /// FIG-03: the same scale is used for both series within each metric. Tick meters
    /// depict non-negative magnitude only; the actual signed value is always displayed.
    private func rowView(_ row: Row) -> some View {
        let largest = max(max(row.a, row.b), 0)
        let fa = largest > 0 ? max(row.a, 0) / largest : 0
        let fb = largest > 0 ? max(row.b, 0) / largest : 0
        return VStack(alignment: .leading, spacing: SR.Space.s6) {
            Text(row.label)
                .srSemanticFont(.bodyMD)
                .foregroundStyle(Color.sr.textSecondary)
                .accessibilityIdentifier("compare-metric-\(row.id)-title")
            // One layout, four stable subviews. At large types each value moves
            // above its own meter; at standard type both use a shared value
            // column and equal meter width.
            ComparisonMetricLayout(stacked: dynamicTypeSize > .large, meterHeight: tickHeight) {
                metricValue(row.textA)
                    .accessibilityIdentifier("compare-metric-\(row.id)-first")
                tickMeter(fraction: fa, color: Color.sr.accentEmber)
                metricValue(row.textB)
                    .accessibilityIdentifier("compare-metric-\(row.id)-second")
                tickMeter(fraction: fb, color: Color.sr.chartSeries1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.label): \(first.name) \(row.textA), \(second.name) \(row.textB)")
    }

    private func metricValue(_ value: String) -> some View {
        Text(value)
            .srSemanticFont(.bodyMD)
            .monospacedDigit()
            .foregroundStyle(Color.sr.textPrimary)
    }

    private func tickMeter(fraction: Double, color: Color) -> some View {
        GeometryReader { g in
            let count = 40
            let gap = min(CGFloat(4), max(0, g.size.width / CGFloat(count * 3)))
            let width = max(0, (g.size.width - CGFloat(count - 1) * gap) / CGFloat(count))
            HStack(spacing: gap) {
                ForEach(0..<count, id: \.self) { i in
                    Rectangle()
                        .fill(i < Int((fraction * Double(count)).rounded()) ? color : Color.sr.borderSubtle)
                        .frame(width: width, height: tickHeight)
                }
            }
        }
        .frame(height: tickHeight)
        .accessibilityHidden(true)
    }

    // MARK: - Điểm theo ngày

    private struct Point: Identifiable {
        let key: String
        let day: Date
        let score: Double
        var id: String { "\(key)-\(day.timeIntervalSince1970)" }
    }

    private var points: [Point] {
        guard let h = store.historyForBoard else { return [] }
        var out: [Point] = []
        for item in [first, second] {
            for (day, p) in (h.skills[item.key] ?? [:]) where day >= scoreFormulaSince {
                if let d = SRDate.boardDay(day) { out.append(Point(key: item.key, day: d, score: p.score)) }
            }
        }
        return out.sorted { $0.day < $1.day }
    }

    private struct Day: Identifiable {
        let id: Date
        let a: Double?
        let b: Double?
    }

    /// Bảy ngày gần nhất có điểm (từ ngày đổi công thức), hai chuỗi theo cùng ngày.
    private var days: [Day] {
        let pts = points
        guard let firstDay = pts.first?.day, let lastDay = pts.last?.day else { return [] }
        let byDay = Dictionary(grouping: pts, by: \.day)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        // An absent calendar day creates a gap, rather than connecting unrelated samples.
        let start = max(firstDay, calendar.date(byAdding: .day, value: -6, to: lastDay) ?? firstDay)
        return (0..<7).compactMap { offset in
            guard let d = calendar.date(byAdding: .day, value: offset, to: start), d <= lastDay else { return nil }
            let list = byDay[d] ?? []
            return Day(id: d,
                       a: list.first { $0.key == first.key }?.score,
                       b: list.first { $0.key == second.key }?.score)
        }
    }

    private static var dayLabel: DateFormatter {
        SRDate.formatter(template: "MMMd", locale: L10n.locale, timeZone: .gmt)
    }

    /// Real history only: a missing day breaks its corresponding line. The no-history
    /// state is explicit and does not fabricate points; the smoke validator still needs
    /// a separately verified live history result.
    private var chartCard: some View {
        let days = self.days
        let values = days.flatMap { [$0.a, $0.b] }.compactMap { $0 }
        let lo = values.min() ?? 0
        let hi = values.max() ?? 0
        return VStack(alignment: .leading, spacing: SR.Space.s16) {
            HStack(spacing: SR.Space.s8) {
                SRIcon(name: "teera-analytics-01", size: 16)
                    .foregroundStyle(Color.sr.textPrimary)
                    .padding(6)
                    .background(Color.sr.bgCanvas, in: RoundedRectangle(cornerRadius: 8))
                    .accessibilityHidden(true)
                SRViewportText(text: L10n.choose("Hot score per day", "Điểm nóng theo ngày"),
                               role: .bodyEmphasized, foreground: Color.sr.textPrimary,
                               surface: Color.sr.bgHover, identifier: "compare-history-card",
                               isHeader: true)
            }
            if let latest = days.last {
                let observedDays = days.filter { $0.a != nil || $0.b != nil }.count
                SRViewportText(text: L10n.choose(observedDays == 1 ? "1 day of history" : "\(observedDays) days of history",
                                                 "\(observedDays) ngày có lịch sử"),
                               role: .summary, foreground: Color.sr.textSecondary,
                               surface: Color.sr.bgHover)
                if let value = latest.a {
                    Text("\(first.name) · \(Self.dayLabel.string(from: latest.id))")
                        .srSemanticFont(.captionRegular)
                        .foregroundStyle(Color.sr.textSecondary)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: SR.Space.s8) {
                            historyScore(value)
                            historyDelta(current: value, previous: days.dropLast().last?.a)
                        }
                        VStack(alignment: .leading, spacing: SR.Space.s4) {
                            historyScore(value)
                            historyDelta(current: value, previous: days.dropLast().last?.a)
                        }
                    }
                }
                GeometryReader { geometry in
                    ZStack {
                        seriesPath(days.map { $0.a },
                                   size: geometry.size, lo: lo, hi: hi, color: Color.sr.accentEmber, shaded: true)
                        seriesPath(days.map { $0.b },
                                   size: geometry.size, lo: lo, hi: hi, color: Color.sr.chartSeries1)
                    }
                }
                .frame(height: 120)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(days.map(dayAccessibility).joined(separator: "; "))
                HStack {
                    Text(Self.dayLabel.string(from: days[0].id))
                    Spacer()
                    if days.count > 1 { Text(Self.dayLabel.string(from: latest.id)) }
                }
                .srSemanticFont(.captionRegular)
                .foregroundStyle(Color.sr.textSecondary)
                VStack(alignment: .leading, spacing: SR.Space.s8) {
                    historyLegend(first.name, color: Color.sr.accentEmber, values: days.map { $0.a })
                    historyLegend(second.name, color: Color.sr.chartSeries1, values: days.map { $0.b })
                }
            } else {
                SRViewportText(text: L10n.choose("No comparable history available yet.", "Chưa có lịch sử để so sánh."),
                               role: .body, foreground: Color.sr.textSecondary,
                               surface: Color.sr.bgHover)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(SR.Space.s16)
        .srOverlayCard()
    }

    private func historyScore(_ value: Double) -> some View {
        Text(ScoreText.number(value, places: 3))
            .srSemanticFont(.headingH3)
            .foregroundStyle(Color.sr.accentEmberText)
            .monospacedDigit()
            .accessibilityLabel("\(first.name): \(ScoreText.number(value, places: 3))")
    }

    @ViewBuilder
    private func historyDelta(current: Double, previous: Double?) -> some View {
        // A day-over-day change is shown only when the preceding calendar day has a real value.
        if let previous {
            let delta = current - previous
            let positive = delta > 0
            let label = delta == 0 ? "0" : (positive ? "↑ " : "↓ ") + ScoreText.number(abs(delta), places: 3)
            Text(label)
                .srSemanticFont(.captionRegular)
                .monospacedDigit()
                .foregroundStyle(positive ? Color.sr.statusSuccessText : Color.sr.textSecondary)
                .padding(.horizontal, SR.Space.s8)
                .padding(.vertical, SR.Space.s4)
                .background(positive ? Color.sr.statusSuccessBg : Color.sr.bgCanvas, in: Capsule())
        }
    }

    private func historyLegend(_ name: String, color: Color, values: [Double?]) -> some View {
        // Use the visible date-domain endpoints, not the first/last nonnil sample.
        // Missing endpoints are explicit; no fabricated point or implied change.
        let start = values.first.flatMap { $0 }.map { ScoreText.number($0, places: 3) } ?? "—"
        let end = values.last.flatMap { $0 }.map { ScoreText.number($0, places: 3) } ?? "—"
        let interval = values.count > 1 ? "\(start) → \(end)" : end
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: SR.Space.s8) {
                legend(name, color)
                Spacer(minLength: SR.Space.s8)
                Text(interval).srSemanticFont(.captionRegular).monospacedDigit().fixedSize()
            }
            VStack(alignment: .leading, spacing: SR.Space.s4) {
                legend(name, color)
                Text(interval).srSemanticFont(.captionRegular).monospacedDigit()
            }
        }
        .foregroundStyle(Color.sr.textSecondary)
        .accessibilityElement(children: .combine)
    }

    private func seriesPath(_ values: [Double?], size: CGSize, lo: Double, hi: Double, color: Color, shaded: Bool = false) -> some View {
        let inset: CGFloat = 5
        let width = max(0, size.width - 2 * inset)
        let height = max(0, size.height - 2 * inset)
        let denominator = max(hi - lo, 0.0001)
        let points: [CGPoint?] = values.enumerated().map { i, value in
            guard let value else { return nil }
            let x = values.count > 1 ? inset + width * CGFloat(i) / CGFloat(values.count - 1) : size.width / 2
            let y = hi > lo ? inset + height * CGFloat(1 - (value - lo) / denominator) : size.height / 2
            return CGPoint(x: x, y: y)
        }
        return ZStack {
            if shaded {
                // Each contiguous run is filled separately: no line or area across missing days.
                Path { path in
                    var segment: [CGPoint] = []
                    func closeSegment() {
                        guard segment.count > 1, let start = segment.first, let end = segment.last else {
                            segment.removeAll(); return
                        }
                        path.move(to: CGPoint(x: start.x, y: size.height - inset))
                        for point in segment { path.addLine(to: point) }
                        path.addLine(to: CGPoint(x: end.x, y: size.height - inset))
                        path.closeSubpath()
                        segment.removeAll()
                    }
                    for point in points {
                        if let point { segment.append(point) } else { closeSegment() }
                    }
                    closeSegment()
                }
                .fill(LinearGradient(colors: [color.opacity(0.26), color.opacity(0.02)],
                                     startPoint: .top, endPoint: .bottom))
            }
            Path { path in
                var previousExists = false
                for point in points {
                    guard let point else { previousExists = false; continue }
                    if previousExists { path.addLine(to: point) } else { path.move(to: point) }
                    previousExists = true
                }
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                if let point {
                    Circle().fill(color).frame(width: 7, height: 7).position(point)
                }
            }
        }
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
                .srSemanticFont(.bodyLG)
                .foregroundStyle(Color.sr.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Giữ một skill

    private var keepButtons: some View {
        let layout = dynamicTypeSize > .large
            ? AnyLayout(VStackLayout(spacing: SR.Space.s12))
            : AnyLayout(HStackLayout(spacing: SR.Space.s12))
        return layout {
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
                .font(.body.weight(.medium))
                .foregroundStyle(Color.sr.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SR.Space.s12)
                .padding(.vertical, SR.Space.s8)
                .frame(maxWidth: .infinity, minHeight: max(44, SR.Size.controlLg))
                .background(Color.sr.actionSecondaryBg, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.sr.borderDefault, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .accessibilityHint(L10n.choose("Removes \(drop.name) from Saved", "Xóa \(drop.name) khỏi Đã lưu"))
    }
}

/// Keeps both meter lengths strictly comparable while preserving the same
/// value/text identities when the content size changes.
private struct ComparisonMetricLayout: Layout {
    let stacked: Bool
    let meterHeight: CGFloat
    private let rowGap: CGFloat = SR.Space.s6
    private let columnGap: CGFloat = SR.Space.s12

    private func measurements(_ width: CGFloat, _ subviews: Subviews) -> (stack: Bool, labelWidth: CGFloat, first: CGSize, second: CGSize) {
        let naturalA = subviews[0].sizeThatFits(.unspecified)
        let naturalB = subviews[2].sizeThatFits(.unspecified)
        let labelWidth = max(naturalA.width, naturalB.width)
        let useStack = stacked || labelWidth + columnGap >= width * 0.6
        let textWidth = useStack ? width : labelWidth
        return (useStack, labelWidth, subviews[0].sizeThatFits(.init(width: textWidth, height: nil)),
                subviews[2].sizeThatFits(.init(width: textWidth, height: nil)))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 4 else { return .zero }
        let offeredWidth = proposal.width ?? 300
        let width = offeredWidth.isFinite ? max(0, offeredWidth) : 300
        let m = measurements(width, subviews)
        let height = m.stack
            ? m.first.height + m.second.height + meterHeight * 2 + rowGap * 3
            : max(m.first.height, meterHeight) + max(m.second.height, meterHeight) + rowGap
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 4 else { return }
        let m = measurements(bounds.width, subviews)
        if m.stack {
            var y = bounds.minY
            for (valueIndex, meterIndex, valueSize) in [(0, 1, m.first), (2, 3, m.second)] {
                subviews[valueIndex].place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading,
                                          proposal: .init(width: bounds.width, height: valueSize.height))
                y += valueSize.height + rowGap
                subviews[meterIndex].place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading,
                                          proposal: .init(width: bounds.width, height: meterHeight))
                y += meterHeight + rowGap
            }
        } else {
            let meterWidth = max(0, bounds.width - columnGap - m.labelWidth)
            var y = bounds.minY
            for (valueIndex, meterIndex, valueSize) in [(0, 1, m.first), (2, 3, m.second)] {
                let height = max(valueSize.height, meterHeight)
                subviews[meterIndex].place(at: CGPoint(x: bounds.minX, y: y + height / 2), anchor: .leading,
                                          proposal: .init(width: meterWidth, height: meterHeight))
                subviews[valueIndex].place(at: CGPoint(x: bounds.maxX, y: y + height / 2), anchor: .trailing,
                                          proposal: .init(width: m.labelWidth, height: valueSize.height))
                y += height + rowGap
            }
        }
    }
}
