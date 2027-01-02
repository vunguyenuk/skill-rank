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

    /// Ngày bắt đầu công thức hot-v2 (chỉ lượt cài tăng trên skills.sh): điểm trước ngày này tính khác nên không vẽ chung.
    private let scoreFormulaSince = "2027-01-02"

    private var a: BoardSkill? { store.board?.skills.first { $0.key == first.key } }
    private var b: BoardSkill? { store.board?.skills.first { $0.key == second.key } }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: SR.Space.s20) {
                    BackButton(title: L10n.choose("Watch", "Theo dõi")) { dismiss() }
                    ScreenHeader(title: L10n.t("Compare"),
                                 summary: shared.isEmpty ? L10n.choose("Review both skills before choosing what to keep.", "Xem cả hai skill trước khi chọn giữ lại.") : L10n.choose("Shared terms: \(Overlap.list(shared)). Compare both before deciding.", "Từ khóa chung: \(Overlap.list(shared)). So sánh trước khi quyết định."))
                    VStack(alignment: .leading, spacing: SR.Space.s16) {
                        scoreCard
                        evidenceCard
                        // Figma 347:8992 (31/12): thẻ "How they differ" ngay sau thẻ điểm.
                        if let a, let b { CompareNotesCard(first: first, second: second, a: a, b: b) }
                        headToHead
                        chartCard.id("compare-history-chart")
                        keepButtons
                    }
                }
                .padding(.horizontal, SR.Space.s20)
                .padding(.top, SR.Space.s8)
                // Chừa chỗ cho thanh tab nổi để thẻ cuối và câu tóm tắt không bị che (Figma 404:7118).
                .padding(.bottom, 140)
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
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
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
        var knownA = true
        var knownB = true
    }

    /// Cùng một thang cho cả hai skill. Một bên không có số thì ghi "Unknown", không vẽ vạch và không coi là 0.
    /// Cả hai bên đều không có số thì bỏ hàng đó.
    private var rows: [Row] {
        var out: [Row] = []
        func add(_ id: String, _ label: String, _ va: Double?, _ vb: Double?, _ text: (Double) -> String, scored: Bool = true) {
            guard va != nil || vb != nil else { return }
            out.append(Row(id: id, label: label, a: va ?? 0, b: vb ?? 0,
                           textA: va.map(text) ?? unknownText, textB: vb.map(text) ?? unknownText,
                           scored: scored, knownA: va != nil, knownB: vb != nil))
        }
        add("gain", L10n.t("Install growth today"),
            a.flatMap { $0.gainBasis == "installs" ? $0.gain : nil }, b.flatMap { $0.gainBasis == "installs" ? $0.gain : nil },
            { signed(Int($0)) })
        add("installs", L10n.t("Total installs"), a?.installs.map { Double($0) }, b?.installs.map { Double($0) },
            { ScoreText.grouped(Int($0)) })
        add("commits", L10n.choose("Changes to the skill folder, 90 days", "Số lần sửa thư mục skill, 90 ngày"),
            a?.maintenance?.commits90d.map { Double($0) }, b?.maintenance?.commits90d.map { Double($0) },
            { ScoreText.grouped(Int($0)) })
        add("stars", L10n.choose("GitHub stars of the whole repository", "Sao GitHub của cả kho"),
            a?.repoStars.map { Double($0) }, b?.repoStars.map { Double($0) }, { ScoreText.grouped(Int($0)) })
        add("tokens", L10n.choose("SKILL.md size in tokens · smaller uses less room", "Cỡ SKILL.md tính bằng token · nhỏ hơn thì tốn ít chỗ hơn"),
            a?.skillMdTokens.map { Double($0) }, b?.skillMdTokens.map { Double($0) },
            { L10n.choose("\(ScoreText.grouped(Int($0))) tokens", "\(ScoreText.grouped(Int($0))) token") }, scored: false)
        add("length", L10n.t("Length when loaded · shorter uses less room"),
            a?.size.map { Double($0.words) }, b?.size.map { Double($0.words) },
            { L10n.choose("\(ScoreText.grouped(Int($0))) words", "\(ScoreText.grouped(Int($0))) từ") }, scored: false)
        return out
    }

    private var unknownText: String { L10n.choose("Unknown", "Không rõ") }

    // MARK: - Bằng chứng, cùng thang

    /// Bốn ô bằng chứng của hai skill đặt cạnh nhau. Skill không có trên bảng hôm nay thì mọi ô là "Unknown".
    private var evidenceCard: some View {
        let factsA = a.map(Evidence.all)
        let factsB = b.map(Evidence.all)
        let titles = [L10n.choose("Safety", "An toàn"), L10n.choose("Maintenance", "Duy trì"),
                      L10n.choose("Compatibility", "Tương thích"), L10n.choose("Tested by SkillRank", "SkillRank đã thử")]
        return VStack(alignment: .leading, spacing: SR.Space.s16) {
            Text(L10n.choose("BEFORE YOU INSTALL", "TRƯỚC KHI CÀI"))
                .srFont(.monoLabel)
                .foregroundStyle(Color.sr.textSecondary)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(titles.enumerated()), id: \.offset) { index, title in
                VStack(alignment: .leading, spacing: SR.Space.s6) {
                    Text(title)
                        .srFont(.captionRegular)
                        .foregroundStyle(Color.sr.textSecondary)
                    HStack(alignment: .top, spacing: SR.Space.s12) {
                        evidenceSide(factsA?[index], name: first.name)
                        evidenceSide(factsB?[index], name: second.name)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Text(L10n.choose("Separate facts, not a winner. Unknown means SkillRank has no data, not zero.",
                             "Các dữ kiện riêng, không phân thắng thua. Không rõ nghĩa là SkillRank chưa có dữ liệu, không phải bằng 0."))
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SR.Space.s16)
        .srOverlayCard()
    }

    private func evidenceSide(_ fact: EvidenceFact?, name: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: SR.Space.s6) {
            EvidenceDot(level: fact?.level ?? .unknown)
            Text(fact?.value ?? L10n.t("Not on today’s board"))
                .srFont(.bodySM)
                .foregroundStyle(Color.sr.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel("\(name): \(fact?.value ?? L10n.t("Not on today’s board"))")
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
                seriesLegend
                ForEach(rows) { row in rowView(row) }
            }
            .padding(SR.Space.s16)
            .srOverlayCard()
        }
    }

    private var seriesLegend: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: SR.Space.s16) {
                legend(first.name, Color.sr.accentEmber)
                legend(second.name, Color.sr.chartSeries1)
            }
            VStack(alignment: .leading, spacing: SR.Space.s6) {
                legend(first.name, Color.sr.accentEmber)
                legend(second.name, Color.sr.chartSeries1)
            }
        }
    }

    /// FIG-03: the same scale is used for both series within each metric. Tick meters
    /// depict non-negative magnitude only; the actual signed value is always displayed.
    private func rowView(_ row: Row) -> some View {
        let largest = max(max(row.knownA ? row.a : 0, row.knownB ? row.b : 0), 0)
        let fa = largest > 0 && row.knownA ? max(row.a, 0) / largest : 0
        let fb = largest > 0 && row.knownB ? max(row.b, 0) / largest : 0
        return VStack(alignment: .leading, spacing: SR.Space.s6) {
            Text(row.label)
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: SR.Space.s4) {
                    metricValue(row.textA)
                    tickMeter(fraction: fa, color: Color.sr.accentEmber)
                    metricValue(row.textB)
                    tickMeter(fraction: fb, color: Color.sr.chartSeries1)
                }
            } else {
                // One shared trailing value column: unequal digit counts cannot
                // change either series' tick width or distort the comparison.
                HStack(alignment: .top, spacing: SR.Space.s12) {
                    VStack(spacing: SR.Space.s6) {
                        tickMeter(fraction: fa, color: Color.sr.accentEmber)
                        tickMeter(fraction: fb, color: Color.sr.chartSeries1)
                    }
                    VStack(alignment: .trailing, spacing: SR.Space.s6) {
                        metricValue(row.textA).frame(height: tickHeight)
                        metricValue(row.textB).frame(height: tickHeight)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.label): \(first.name) \(row.textA), \(second.name) \(row.textB)")
    }

    private func metricValue(_ value: String) -> some View {
        Text(value)
            .srFont(dynamicTypeSize.isAccessibilitySize ? .labelMD : .captionRegular)
            .monospacedDigit()
            .foregroundStyle(Color.sr.textPrimary)
            .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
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
                Text(L10n.choose("Hot score per day", "Điểm nóng theo ngày"))
                    .srFont(.titleMD)
                    .foregroundStyle(Color.sr.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            if let latest = days.last {
                let observedDays = days.filter { $0.a != nil || $0.b != nil }.count
                Text(L10n.choose(observedDays == 1 ? "1 day of history" : "\(observedDays) days of history",
                                 "\(observedDays) ngày có lịch sử"))
                    .srFont(.bodyMD)
                    .foregroundStyle(Color.sr.textSecondary)
                if let value = latest.a {
                    Text("\(first.name) · \(Self.dayLabel.string(from: latest.id))")
                        .srFont(.captionRegular)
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
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textSecondary)
                VStack(alignment: .leading, spacing: SR.Space.s8) {
                    historyLegend(first.name, color: Color.sr.accentEmber, values: days.map { $0.a })
                    historyLegend(second.name, color: Color.sr.chartSeries1, values: days.map { $0.b })
                }
            } else {
                Text(L10n.choose("No comparable history available yet.", "Chưa có lịch sử để so sánh."))
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(SR.Space.s16)
        .srOverlayCard()
        .accessibilityIdentifier("compare-history-card")
    }

    private func historyScore(_ value: Double) -> some View {
        Text(ScoreText.number(value, places: 3))
            .srFont(.headingH3)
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
                .srFont(.captionRegular)
                .monospacedDigit()
                // Figma 404:7118 (31/12): xanh khi tăng, đỏ khi giảm, xám khi không đổi.
                .foregroundStyle(positive ? Color.sr.statusSuccessText : (delta < 0 ? Color.sr.statusDangerText : Color.sr.textSecondary))
                .padding(.horizontal, SR.Space.s8)
                .padding(.vertical, SR.Space.s4)
                .background(positive ? Color.sr.statusSuccessBg : (delta < 0 ? Color.sr.statusDangerBg : Color.sr.bgCanvas), in: Capsule())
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
                Text(interval).srFont(.captionRegular).monospacedDigit().fixedSize()
            }
            VStack(alignment: .leading, spacing: SR.Space.s4) {
                legend(name, color)
                Text(interval).srFont(.captionRegular).monospacedDigit()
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
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Giữ một skill

    private var keepButtons: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: SR.Space.s12) {
                    keepButton(first, drop: second)
                    keepButton(second, drop: first)
                }
            } else {
                HStack(spacing: SR.Space.s12) {
                    keepButton(first, drop: second)
                    keepButton(second, drop: first)
                }
            }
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
