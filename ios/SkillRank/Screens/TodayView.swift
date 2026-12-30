import SwiftUI
import UIKit

/// Màn Today: bảng của sáng nay, lọc "For you" theo lĩnh vực đã chọn hoặc "All".
struct TodayView: View {
    @Environment(BoardStore.self) private var store
    @Environment(\.openURL) private var openURL
    @AppStorage("selectedFields") private var selectedFieldsRaw = "Design,Engineering"
    @State private var filter: Filter = .forYou
    @State private var query = ""
    @State private var viewportHeight: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var retrying = false
    @State private var openSkill: BoardSkill?
    @State private var showsSettings = false
    @State private var showsScoreHelp = false
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(DailyNotification.minutesKey) private var dailyBoardMinutes = 8 * 60
    @AppStorage("todayTipsSeen") private var tipsSeen = false
    @AppStorage("notificationsOffNoteHidden") private var offNoteHidden = false
    @State private var notificationsOn = true
    @State private var showScoreTip = false
    @State private var showBadgeTip = false
    @State private var advancingTip = false
    /// Neo khi cuộn (Figma "Today · Scrolled" 316:6885): tiêu đề lớn đã cuộn khuất, và ô tìm kiếm đã chạm thanh trên.
    @State private var titleOut = false
    @State private var controlsPinned = false
    private static let scrollSpace = "todayScroll"
    private static let barHeight: CGFloat = 44

    /// Bản dựng thử trên máy Mac của GitHub không hiện gợi ý, để ảnh chụp giữ đúng màn.
    private var isCIRun: Bool {
        return BoardStore.captureFlag("-ci-open-first-skill") || BoardStore.captureFlag("-ci-skip-onboarding")
    }

    /// Today chỉ có For you và All (Vu 30/12: không lặp nút lọc lĩnh vực với tab Fields).
    /// Lọc theo lĩnh vực chỉ đến từ tab Fields, và hiện thêm đúng một chip của lĩnh vực đó.
    enum Filter: Hashable { case forYou, all, field(FieldFilter) }

    /// App hiện 10 skill đầu của All hoặc của lĩnh vực đã chọn (src/board.ts).
    private let visibleCount = 10
    @State private var showsAllRows = false

    private var selectedFields: Set<String> {
        Set(selectedFieldsRaw.split(separator: ",").map(String.init).filter { !$0.isEmpty })
    }

    var body: some View {
        NavigationStack {
            board
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(isPresented: $showsSettings) { SettingsView() }
        }
    }

    private var board: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SR.Space.s16) {
                ScreenHeader(title: L10n.t("Today"), summary: summaryLine,
                             trailingIcon: "teera-settings-02", trailingLabel: L10n.t("Settings"),
                             trailingAction: { showsSettings = true },
                             summaryAction: store.board == nil ? nil : { showsScoreHelp = true },
                             summaryHint: L10n.t("Explains how the hot score works"))
                    .onGeometryChange(for: Bool.self) { proxy in
                        // Dòng tiêu đề lớn (cao 40) đã đi khuất mép trên.
                        proxy.frame(in: .named(Self.scrollSpace)).minY < -40
                    } action: { titleOut = $0 }

                if store.board != nil, !notificationsOn, !offNoteHidden {
                    NotificationsOffCard(minutes: dailyBoardMinutes, onTurnOn: turnOnNotifications) {
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { offNoteHidden = true }
                    }
                }

                // Figma 2436391950409595772: lúc đang tải và lúc bảng hôm nay chưa ra cũng có ô tìm kiếm và hàng chip.
                if store.phase != .failedNothingSaved {
                    controls(showBanners: true)
                        .onGeometryChange(for: Bool.self) { proxy in
                            // Ô tìm kiếm chạm chỗ của nó trong thanh neo (dưới tiêu đề nhỏ 44, đệm trên 4).
                            proxy.frame(in: .named(Self.scrollSpace)).minY <= Self.barHeight + SR.Space.s4
                        } action: { controlsPinned = $0 }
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
        // Keep illustrated empty states vertically centered in the available content area.
        // At accessibility sizes, retain natural expansion/scrolling rather than enforcing a large minimum.
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
        .onChange(of: filter) { _, _ in showsAllRows = false }
        .scrollDismissesKeyboard(.interactively)
        .coordinateSpace(name: Self.scrollSpace)
        .background(Color.sr.bgCanvas)
        .overlay(alignment: .top) {
            if titleOut && !dynamicTypeSize.isAccessibilitySize && store.phase != .failedNothingSaved { pinnedHeader }
        }
        .task { notificationsOn = await DailyNotification.isOn() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { notificationsOn = await DailyNotification.isOn() } }
        }
        .onChange(of: store.board?.date, initial: true) { _, date in
            guard date != nil, !tipsSeen, !isCIRun, !showScoreTip else { return }
            Task {
                try? await Task.sleep(for: .milliseconds(600))
                if !tipsSeen && openSkill == nil { showScoreTip = true }
            }
        }
        .refreshable { await store.refresh(force: true) }
        // Chạm một skill trên widget: mở đúng trang chi tiết khi bảng đã có.
        .onChange(of: store.pendingSkillKey, initial: true) { _, _ in openPendingSkill() }
        .onChange(of: store.pendingFieldFilter, initial: true) { _, _ in applyPendingField() }
        .onChange(of: store.board?.date) { _, _ in openPendingSkill() }
        // Chỉ cho bản dựng thử trên máy Mac của GitHub: mở sẵn skill đầu để chụp màn chi tiết.
        .onChange(of: store.board?.date, initial: true) { _, _ in
            if BoardStore.captureFlag("-ci-open-first-skill"), openSkill == nil {
                openSkill = store.board?.skills.first
            }
        }
        .sheet(isPresented: $showsScoreHelp) {
            HotScoreExplainer()
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(SR.Radius.sheet)
                .presentationBackground(Color.sr.bgRaised)
        }
        .sheet(item: $openSkill, onDismiss: dismissSearchKeyboard) { skill in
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

    // A result selection ends text entry. Do not restore a keyboard over the tab bar
    // when the detail sheet closes; keep the query and filtered results intact.
    private func dismissSearchKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    /// Ô tìm kiếm và hàng chip, cách nhau 12.
    private func controls(showBanners: Bool = false) -> some View {
        let duplicated = showBanners && controlsPinned && !dynamicTypeSize.isAccessibilitySize
        return VStack(alignment: .leading, spacing: SR.Space.s12) {
            SearchField(text: $query, placeholder: L10n.t("Search skills"))
                .opacity(duplicated ? 0 : 1)
                .accessibilityHidden(duplicated)
                .allowsHitTesting(!duplicated)
            if showBanners {
                ForEach(banners, id: \.message) { banner in
                    SRBanner(message: banner.message, tone: banner.tone)
                }
            }
            ChipRow {
                FilterChip(label: forYouLabel, dot: nil, count: chipCount(.forYou), isOn: filter == .forYou) { filter = .forYou }
                FilterChip(label: L10n.t("All"), dot: nil, count: chipCount(.all), isOn: filter == .all) { filter = .all }
                if case .field(let picked) = filter {
                    // Chạm lại chip lĩnh vực thì bỏ lọc, về All.
                    FilterChip(label: fieldLabel(picked), dot: fieldDot(picked), count: chipCount(filter), isOn: true) { filter = .all }
                        .accessibilityHint(L10n.choose("Clears this field and shows all skills", "Bỏ lọc lĩnh vực, hiện tất cả skill"))
                        .accessibilityIdentifier("today-field-chip")
                }
            }
            .opacity(duplicated ? 0 : 1)
            .accessibilityHidden(duplicated)
            .allowsHitTesting(!duplicated)
        }
    }

    /// Thanh neo khi cuộn: "Today" 17 SemiBold giữa, nút cài đặt phải; khi ô tìm kiếm chạm thanh thì
    /// ô tìm kiếm và hàng chip dính ngay dưới (đệm 4/20/12/20). Nền canvas kéo lên tới thanh trạng thái, viền dưới 1px.
    private var pinnedHeader: some View {
        VStack(spacing: 0) {
            ZStack {
                Text(L10n.t("Today"))
                    .srFont(.navTitle)
                    .foregroundStyle(Color.sr.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                HStack {
                    Spacer()
                    Button { showsSettings = true } label: {
                        SRIcon(name: "teera-settings-02", size: 24)
                            .foregroundStyle(Color.sr.iconSecondary)
                            .frame(width: SR.Size.controlLg, height: SR.Size.controlLg)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel(L10n.t("Settings"))
                    .accessibilityInputLabels([L10n.t("Settings"), L10n.choose("Preferences", "Tùy chọn")])
                }
                .padding(.trailing, SR.Space.s20 - 10)
            }
            .frame(height: Self.barHeight)
            if controlsPinned {
                controls()
                    .padding(.horizontal, SR.Space.s20)
                    .padding(.top, SR.Space.s4)
                    .padding(.bottom, SR.Space.s12)
            }
            Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
        }
        .background(Color.sr.bgCanvas, ignoresSafeAreaEdges: .top)
    }

    @ViewBuilder
    private var content: some View {
        if let board = store.board {
            let matches = rows(from: board)
            let visibleRows = trimmedQuery.isEmpty && !showsAllRows ? Array(matches.prefix(visibleCount)) : matches
            if visibleRows.isEmpty {
                if !trimmedQuery.isEmpty {
                    Text(L10n.t("No skills on today’s board match."))
                        .srFont(.bodyMD)
                        .foregroundStyle(Color.sr.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, SR.Space.s20)
               } else {
                    EmptyState(icon: "teera-information-circle",
                               title: L10n.t("Nothing in this field today"),
                               message: L10n.t("Switch to All to see the whole board."),
                               actionTitle: L10n.t("Show All")) { filter = .all }
                        .frame(minHeight: 320)
                }
           } else {
                VStack(spacing: 0) {
                    let firstUnchecked = visibleRows.firstIndex(where: \.isUnchecked)
                    ForEach(Array(visibleRows.enumerated()), id: \.element.id) { index, skill in
                        Button {
                            dismissSearchKeyboard()
                            openSkill = skill
                        } label: {
                            SkillRow(skill: skill,
                                     position: index + 1,
                                     showsDivider: index < visibleRows.count - 1,
                                     firstDay: board.firstDay,
                                     scoreTip: index == 0 ? $showScoreTip : nil,
                                     badgeTip: index == firstUnchecked ? $showBadgeTip : nil,
                                     onScoreTip: { nextTip(hasBadge: firstUnchecked != nil) },
                                     onBadgeTip: { showBadgeTip = false },
                                     onScoreTipDismiss: scoreTipClosed,
                                     onBadgeTipDismiss: { tipsSeen = true })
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
                .padding(.horizontal, SR.Space.s16)
                .padding(.vertical, SR.Space.s4)
                .srCard()
                if trimmedQuery.isEmpty && matches.count > visibleCount {
                    SRButton(title: showsAllRows ? L10n.choose("Show Top 10", "Hiện Top 10") : L10n.choose("Show all \(matches.count) skills", "Hiện tất cả \(matches.count) skill"), style: .secondary, fullWidth: true) {
                        showsAllRows.toggle()
                    }
                    .accessibilityIdentifier("today-show-more")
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
                       message: L10n.t("Connect to the internet and try again. Your saved skills are still on the Saved tab."),
                       actionTitle: L10n.t("Try Again")) {
                Task { await store.refresh(force: true) }
            }
            .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? 420 : max(420, viewportHeight * 0.80))
        }
    }

    private func openPendingSkill() {
        guard let key = store.pendingSkillKey, let board = store.board else { return }
        store.pendingSkillKey = nil
        if let skill = board.skills.first(where: { $0.key == key }) {
            showScoreTip = false
            openSkill = skill
        }
    }

    /// Thẻ 1 đóng: bấm Next thì sang thẻ 2 (nếu có dòng chưa kiểm an toàn), còn lại coi như đã xem.
    private func scoreTipClosed() {
        if !advancingTip { tipsSeen = true }
    }

    /// Bấm Next ở thẻ 1: đóng thẻ 1 rồi mở thẻ 2 khi thẻ 1 đã đóng hẳn. Không chờ sự kiện đóng của
    /// thẻ 1 (có bản iOS không báo), và chờ đủ lâu để iPhone mở được thẻ mới.
    private func nextTip(hasBadge: Bool) {
        guard hasBadge else {
            showScoreTip = false
            tipsSeen = true
            return
        }
        advancingTip = true
        showScoreTip = false
        Task {
            try? await Task.sleep(for: .milliseconds(650))
            showBadgeTip = true
            try? await Task.sleep(for: .milliseconds(300))
            advancingTip = false
        }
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

    private var forYouLabel: String {
        let n = selectedFields.count
        return n == 0 ? L10n.t("For you") : L10n.choose("For you · \(n) field\(n == 1 ? "" : "s")", "Dành cho bạn · \(n) lĩnh vực")
    }

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    /// Số skill của từng nút lọc (Figma 30/12), đếm trên đúng danh sách Today dùng, chưa tính chữ gõ.
    /// Chưa có bảng thì không hiện số.
    private func chipCount(_ chip: Filter) -> Int? {
        guard let board = store.board else { return nil }
        return skills(for: chip, in: board.skills.filter { !$0.hasFailedAudit }).count
    }

    private func skills(for chip: Filter, in skills: [BoardSkill]) -> [BoardSkill] {
        switch chip {
        case .all:
            return skills
        case .forYou:
            return selectedFields.isEmpty ? skills : skills.filter { !selectedFields.isDisjoint(with: $0.fields) }
        case .field(let picked):
            return skills.filter(picked.matches)
        }
    }

    private func fieldLabel(_ picked: FieldFilter) -> String {
        switch picked {
        case .field(let f): return L10n.t(f.rawValue)
        case .none: return L10n.t("No field yet")
        }
    }

    private func fieldDot(_ picked: FieldFilter) -> Color? {
        if case .field(let f) = picked { return f.color }
        return nil
    }

    /// Chạm một dòng ở tab Fields: lọc Today theo lĩnh vực đó, xoá chữ đang gõ để thấy cả nhóm.
    private func applyPendingField() {
        guard let picked = store.pendingFieldFilter else { return }
        store.pendingFieldFilter = nil
        query = ""
        filter = .field(picked)
    }

    /// Lọc theo chip rồi theo chữ gõ (tên và mô tả). Không gõ gì: 10 skill đầu; có gõ: mọi skill khớp trên bảng.
    private func rows(from board: Board) -> [BoardSkill] {
        // Skill có bên kiểm của skills.sh ghi "fail" không hiện trên Today.
        let skills = board.skills.filter { !$0.hasFailedAudit }
        let byChip = self.skills(for: filter, in: skills)
        let q = trimmedQuery
        guard !q.isEmpty else { return byChip }
        return byChip.filter { $0.name.localizedCaseInsensitiveContains(q) || ($0.description ?? "").localizedCaseInsensitiveContains(q) }
    }

    // MARK: - Chữ trên đầu màn

    private static var boardLocalDateString: String {
        SRDate.formatter(format: "yyyy-MM-dd", locale: SRDate.posix,
                         timeZone: TimeZone(identifier: "Asia/Ho_Chi_Minh") ?? .gmt).string(from: Date())
    }

    private var summaryLine: String? {
        guard let board = store.board else {
            return store.phase == .loading ? L10n.t("Loading today’s board…") : L10n.t("No board on this phone yet.")
        }
        let total = board.skills.count
        let base: String
        if store.isStale {
            base = L10n.choose("Board from \(board.date) · \(total) skills", "Bảng ngày \(board.date) · \(total) skill")
        } else if board.date != Self.boardLocalDateString {
            base = L10n.choose("Latest board: \(board.date) · \(total) skills", "Bảng mới nhất: \(board.date) · \(total) skill")
        } else if board.firstDay {
            base = L10n.choose("First board today · \(total) skills", "Bảng đầu tiên hôm nay · \(total) skill")
        } else {
            let newCount = board.skills.filter(\.isNew).count
            base = newCount > 0 ? L10n.choose("\(newCount) new on your board · \(total) skills", "\(newCount) skill mới · \(total) skill") : L10n.choose("\(total) skills on today’s board", "\(total) skill trong bảng hôm nay")
        }
        // Nhãn cột HOT SCORE trong thẻ đã bỏ (Vu, 23/12): nói cách xếp hạng ở dòng này.
        return base + L10n.t(" · Ranked by hot score")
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
            let left = max(0, SourceInfo.totalSources - board.missing.count)
            let who = names.count == 1 ? names[0] : names.dropLast().joined(separator: ", ") + L10n.choose(" and ", " và ") + names.last!
            list.append((L10n.choose("\(who) didn’t answer at 7:00. Scores use the other \(left) sources.", "\(who) không phản hồi lúc 7:00. Điểm tính từ \(left) nguồn còn lại."), .warning))
        }
        return list
    }
}
