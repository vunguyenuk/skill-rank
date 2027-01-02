import SwiftUI
import UIKit

/// Tab Explore (Figma 601:8705, 02/01): bảng sáng nay, xếp theo Hot today (lượt cài tăng hôm nay trên skills.sh),
/// Trending 7 days (tổng lượt cài tăng 7 ngày, chỉ khi đủ 7 ngày số theo ngày) hoặc Most installed (tổng lượt cài).
/// Mỗi dòng có ba chấm bằng chứng riêng (An toàn, Duy trì, Tương thích), không gộp thành điểm.
/// Tên kiểu giữ là TodayView để bản đồ kiểm thử (traceability) và widget vẫn trỏ đúng.
struct TodayView: View {
    @Environment(BoardStore.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var sort: ExploreSort = .hotToday
    @State private var viewportHeight: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var retrying = false
    @State private var openSkill: BoardSkill?
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(DailyNotification.minutesKey) private var dailyBoardMinutes = 8 * 60
    @AppStorage("notificationsOffNoteHidden") private var offNoteHidden = false
    @State private var notificationsOn = true
    /// Neo khi cuộn: tiêu đề lớn đã khuất thì hiện thanh nhỏ "Explore".
    @State private var titleOut = false
    private static let scrollSpace = "exploreScroll"
    private static let barHeight: CGFloat = 44

    /// App hiện 10 skill đầu; "Show all" mở phần còn lại của bảng (src/board.ts giữ 50).
    private let visibleCount = 10
    @State private var showsAllRows = false

    var body: some View {
        NavigationStack {
            board
                .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var board: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SR.Space.s16) {
                ScreenHeader(date: BoardDateLine.header(store.board), title: L10n.choose("Explore", "Khám phá"), summary: summaryLine)
                    .onGeometryChange(for: Bool.self) { proxy in
                        proxy.frame(in: .named(Self.scrollSpace)).minY < -40
                    } action: { titleOut = $0 }

                if store.board != nil, !notificationsOn, !offNoteHidden {
                    NotificationsOffCard(minutes: dailyBoardMinutes, onTurnOn: turnOnNotifications) {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { offNoteHidden = true }
                    }
                }

                if store.phase != .failedNothingSaved {
                    ForEach(banners, id: \.message) { banner in
                        SRBanner(message: banner.message, tone: banner.tone)
                    }
                    sortChips
                }

                if store.board != nil && (store.isStale || store.isOffline) {
                    Button {
                        retrying = true
                        Task { await store.refresh(force: true); retrying = false }
                    } label: {
                        HStack {
                            if retrying { ProgressView() }
                            Text(retrying ? L10n.t("Refreshing…") : L10n.t("Try Again")).srFont(.labelMD)
                        }.frame(minHeight: 44)
                    }.disabled(retrying)
                    .foregroundStyle(Color.sr.accentEmberText)
                }
                content
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.top, SR.Space.s8)
            .padding(.bottom, SR.Space.s20)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
        .onChange(of: sort) { _, _ in showsAllRows = false }
        .coordinateSpace(name: Self.scrollSpace)
        .background(Color.sr.bgCanvas)
        .overlay(alignment: .top) {
            if titleOut && !dynamicTypeSize.isAccessibilitySize && store.phase != .failedNothingSaved { pinnedHeader }
        }
        .task { notificationsOn = await DailyNotification.isOn() }
        // Trending 7 days cần history.json: chỉ tải khi người dùng chọn nút này, mỗi bảng một lần.
        .task(id: sort) { if sort == .trending7 { await store.loadHistoryIfNeeded() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { notificationsOn = await DailyNotification.isOn() } }
        }
        .refreshable { await store.refresh(force: true) }
        // Chạm một skill trên widget hay thông báo: mở đúng trang chi tiết khi bảng đã có.
        .onChange(of: store.pendingSkillKey, initial: true) { _, _ in openPendingSkill() }
        .onChange(of: store.board?.date) { _, _ in openPendingSkill() }
        // Chỉ cho bản dựng thử trên máy Mac của GitHub: mở sẵn skill đầu để chụp màn chi tiết.
        .onChange(of: store.board?.date, initial: true) { _, _ in
            if BoardStore.captureFlag("-ci-open-first-skill"), openSkill == nil {
                openSkill = store.board?.skills.first
            }
        }
        .sheet(item: $openSkill) { skill in
            if let board = store.board {
                SkillDetailView(skill: skill, board: board)
                    #if DEBUG
                    .modifier(QATextSizeModifier())
                    #endif
                    .presentationDetents([.large])
                    .presentationDragIndicator(.hidden)
                    .presentationCornerRadius(SR.Radius.sheet)
                    .presentationBackground(Color.sr.bgRaised)
            }
        }
    }

    /// Hot today · Trending 7 days · Most installed.
    private var sortChips: some View {
        ChipRow {
            FilterChip(label: L10n.choose("Hot today", "Nóng hôm nay"), dot: Color.sr.textTertiary, isOn: sort == .hotToday) { sort = .hotToday }
                .accessibilityIdentifier("explore-sort-hot")
            FilterChip(label: L10n.choose("Trending 7 days", "Tăng 7 ngày"), dot: Color.sr.textTertiary, isOn: sort == .trending7) { sort = .trending7 }
                .accessibilityIdentifier("explore-sort-trending")
            FilterChip(label: L10n.choose("Most installed", "Cài nhiều nhất"), dot: Color.sr.textTertiary, isOn: sort == .mostInstalled) { sort = .mostInstalled }
                .accessibilityIdentifier("explore-sort-installed")
        }
    }

    /// Thanh neo khi cuộn: "Explore" 17 SemiBold giữa, viền dưới 1px.
    private var pinnedHeader: some View {
        VStack(spacing: 0) {
            Text(L10n.choose("Explore", "Khám phá"))
                .srFont(.navTitle)
                .foregroundStyle(Color.sr.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity)
                .frame(height: Self.barHeight)
            Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
        }
        .background(Color.sr.bgCanvas, ignoresSafeAreaEdges: .top)
    }

    @ViewBuilder
    private var content: some View {
        if let board = store.board {
            let matches = ExploreRanking.sorted(board.skills.filter { !$0.hasFailedAudit }, by: sort, history: store.historyForBoard)
            let visibleRows = showsAllRows ? matches : Array(matches.prefix(visibleCount))
            if visibleRows.isEmpty {
                emptySort
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(visibleRows.enumerated()), id: \.element.id) { index, skill in
                        Button { openSkill = skill } label: {
                            EvidenceSkillRow(skill: skill, metric: metric(for: skill),
                                             showsDivider: index < visibleRows.count - 1)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityHint(L10n.t("Opens the skill’s details"))
                        .accessibilityIdentifier("today-skill-\(skill.key)")
                        .accessibilityActions {
                            if let url = skill.skillFileURL {
                                Button(L10n.choose("Open SKILL.md", "Mở SKILL.md")) { openURL(url) }
                            }
                        }
                    }
                }
                if matches.count > visibleCount {
                    SRButton(title: showsAllRows ? L10n.choose("Show Top 10", "Hiện Top 10") : L10n.choose("Show all \(matches.count) skills", "Hiện tất cả \(matches.count) skill"), style: .secondary, fullWidth: true) {
                        showsAllRows.toggle()
                    }
                    .accessibilityIdentifier("today-show-more")
                }
                if sort == .mostInstalled && !board.coverage.isEmpty {
                    coverageSection(board.coverage)
                }
            }
        } else if store.phase == .loading {
            VStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { index in BoardLoadingRow(showsDivider: index < 6) }
            }
            .padding(.horizontal, SR.Space.s16)
            .srCard()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.t("Loading today’s board"))
        } else {
            EmptyState(illustration: "Illustration-ConnectivityHub-Dark",
                       icon: "teera-alert-circle",
                       title: L10n.t("Can’t load today’s board"),
                       message: L10n.choose("Connect to the internet and try again. Your watched skills are still on the Watch tab.",
                                            "Hãy kết nối mạng rồi thử lại. Skill bạn theo dõi vẫn ở tab Theo dõi."),
                       actionTitle: L10n.t("Try Again")) {
                Task { await store.refresh(force: true) }
            }
            .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? 420 : max(420, viewportHeight * 0.80))
        }
    }

    /// Trending 7 days chưa đủ số: nói thật còn bao nhiêu ngày, không cộng dồn phần có được.
    @ViewBuilder
    private var emptySort: some View {
        if sort == .trending7 {
            let days = ExploreRanking.daysWithDailyInstalls(history: store.historyForBoard)
            EmptyState(icon: "teera-information-circle",
                       title: L10n.choose("Not enough days yet", "Chưa đủ ngày"),
                       message: store.historyForBoard == nil
                           ? L10n.choose("Loading the daily install history…", "Đang tải lịch sử lượt cài theo ngày…")
                           : L10n.choose("Trending needs 7 days of daily install numbers from skills.sh. SkillRank has \(days) so far.",
                                         "Cần số lượt cài theo ngày của 7 ngày từ skills.sh. SkillRank mới có \(days) ngày."),
                       actionTitle: L10n.choose("Show Hot today", "Xem Nóng hôm nay")) { sort = .hotToday }
                .frame(minHeight: 320)
        } else {
            EmptyState(icon: "teera-information-circle",
                       title: L10n.choose("No install numbers on this board", "Bảng này chưa có số lượt cài"),
                       message: L10n.choose("skills.sh did not give install numbers for these skills.", "skills.sh chưa cho số lượt cài của các skill này."),
                       actionTitle: L10n.choose("Show Hot today", "Xem Nóng hôm nay")) { sort = .hotToday }
                .frame(minHeight: 320)
        }
    }

    /// Top lâu năm của skills.sh không có trên bảng hôm nay, kèm lý do (chỉ xem, không mở chi tiết vì không có bằng chứng).
    private func coverageSection(_ entries: [CoverageEntry]) -> some View {
        let sorted = entries.sorted { $0.installs > $1.installs }
        return VStack(alignment: .leading, spacing: SR.Space.s8) {
            Text(L10n.choose("Also in the skills.sh all-time top, not on today’s board", "Cũng trong top lâu năm của skills.sh, không có trên bảng hôm nay"))
                .srFont(.labelMD)
                .foregroundStyle(Color.sr.textPrimary)
                .padding(.top, SR.Space.s8)
            ForEach(Array(sorted.enumerated()), id: \.element.id) { index, entry in
                VStack(alignment: .leading, spacing: SR.Space.s4) {
                    HStack(alignment: .firstTextBaseline, spacing: SR.Space.s8) {
                        Text(entry.name).srFont(.titleMD).foregroundStyle(Color.sr.textPrimary).lineLimit(1)
                        if let repo = entry.repo {
                            Text(repo).srFont(.monoBody).foregroundStyle(Color.sr.textTertiary).lineLimit(1).truncationMode(.middle)
                        }
                        Spacer(minLength: SR.Space.s8)
                        Text(L10n.choose("\(ScoreText.grouped(entry.installs)) installs", "\(ScoreText.grouped(entry.installs)) lượt cài"))
                            .srFont(.bodySMMedium).foregroundStyle(Color.sr.textPrimary).monospacedDigit().fixedSize()
                    }
                    Text(coverageReason(entry))
                        .srFont(.bodySM)
                        .foregroundStyle(Color.sr.textSecondary)
                }
                .padding(.vertical, SR.Space.s12)
                .overlay(alignment: .bottom) {
                    if index < sorted.count - 1 { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1) }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func coverageReason(_ entry: CoverageEntry) -> String {
        switch entry.reason {
        case "scan-flagged":
            return L10n.choose("Left off: a skills.sh scanner reports Warn or Fail", "Không lên bảng: một dịch vụ quét của skills.sh báo Warn hoặc Fail")
        case "install-pattern":
            return L10n.choose("Left off: installs grew in an unusual pattern", "Không lên bảng: lượt cài tăng bất thường")
        default:
            return L10n.choose("Fewer installs gained today than the top 50", "Lượt cài tăng hôm nay thấp hơn top 50")
        }
    }

    private func metric(for skill: BoardSkill) -> String? {
        switch sort {
        case .hotToday:
            guard skill.gainBasis == "installs" else { return nil }
            return L10n.choose("+\(ScoreText.grouped(Int(skill.gain))) installs", "+\(ScoreText.grouped(Int(skill.gain))) lượt cài")
        case .trending7:
            return ExploreRanking.sevenDayGain(key: skill.key, history: store.historyForBoard)
                .map { L10n.choose("+\(ScoreText.grouped(Int($0))) in 7 days", "+\(ScoreText.grouped(Int($0))) trong 7 ngày") }
        case .mostInstalled:
            return skill.installs.map { L10n.choose("\(ScoreText.grouped($0)) installs", "\(ScoreText.grouped($0)) lượt cài") }
        }
    }

    private func openPendingSkill() {
        guard let key = store.pendingSkillKey, let board = store.board else { return }
        store.pendingSkillKey = nil
        if let skill = board.skills.first(where: { $0.key == key }) { openSkill = skill }
    }

    /// Chưa hỏi thì hỏi quyền; đã bị từ chối thì mở phần thông báo trong Settings của iPhone.
    private func turnOnNotifications() {
        Task {
            if await DailyNotification.isDenied() {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    await UIApplication.shared.open(url)
                }
            } else {
                notificationsOn = await DailyNotification.requestAndSchedule()
            }
        }
    }

    // MARK: - Chữ trên đầu màn

    private var summaryLine: String? {
        guard let board = store.board else {
            return store.phase == .loading ? L10n.t("Loading today’s board…") : L10n.t("No board on this phone yet.")
        }
        let day = BoardDateLine.short(board.date)
        let stale = store.isStale ? L10n.choose(" · older board", " · bảng cũ") : ""
        switch sort {
        case .hotToday:
            return L10n.choose("\(day) · ranked by installs gained today on skills.sh", "\(day) · xếp theo lượt cài tăng hôm nay trên skills.sh") + stale
        case .trending7:
            return L10n.choose("\(day) · ranked by installs gained in the last 7 days", "\(day) · xếp theo lượt cài tăng 7 ngày qua") + stale
        case .mostInstalled:
            return L10n.choose("\(day) · ranked by total installs on skills.sh", "\(day) · xếp theo tổng lượt cài trên skills.sh") + stale
        }
    }

    private var banners: [(message: String, tone: SRBanner.Tone)] {
        guard let board = store.board else { return [] }
        var list: [(message: String, tone: SRBanner.Tone)] = []
        if store.isStale {
            list.append((L10n.choose("A newer board is due. Showing the last available board from \(board.date). Safety results may be out of date.", "Đã đến giờ bảng mới. Đang hiển thị bảng ngày \(board.date). Kết quả an toàn có thể đã cũ."), .warning))
        }
        if store.isOffline {
            list.append((L10n.choose("Couldn’t refresh. Showing the board from \(board.date) saved on this phone. Saving still works.", "Không cập nhật được. Đang dùng bảng ngày \(board.date) đã lưu trên máy. Vẫn lưu được skill."), .warning))
        }
        if !board.missing.isEmpty {
            let names = board.missing.map { SourceInfo.displayName[$0.source] ?? $0.source }
            let who = names.count == 1 ? names[0] : names.dropLast().joined(separator: ", ") + L10n.choose(" and ", " và ") + names.last!
            list.append((L10n.choose("\(who) didn’t answer at 7:00. Facts from it may be from an earlier day, shown with their date.",
                                     "\(who) không phản hồi lúc 7:00. Dữ kiện từ nguồn này có thể là của ngày trước, có ghi ngày."), .warning))
        }
        return list
    }
}

/// Dòng ngày trên đầu màn (Figma: "SATURDAY, JANUARY 2") và ngày ngắn ("Jan 2"), lấy từ ngày của bảng.
enum BoardDateLine {
    static func header(_ board: Board?) -> String? {
        guard let board, let date = SRDate.boardDay(board.date) else { return nil }
        return SRDate.formatter(format: "EEEE, MMMM d", locale: L10n.locale, timeZone: .gmt).string(from: date).uppercased(with: L10n.locale)
    }

    static func short(_ day: String) -> String {
        guard let date = SRDate.boardDay(day) else { return day }
        return SRDate.formatter(template: "MMMd", locale: L10n.locale, timeZone: .gmt).string(from: date)
    }
}
