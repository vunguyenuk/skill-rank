import SwiftUI

/// Màn Today: bảng của sáng nay, lọc "For you" theo lĩnh vực đã chọn hoặc "All".
struct TodayView: View {
    @Environment(BoardStore.self) private var store
    @AppStorage("selectedFields") private var selectedFieldsRaw = "Design,Engineering"
    @State private var filter: Filter = .forYou
    @State private var openSkill: BoardSkill?
    @State private var showsSettings = false

    enum Filter: Hashable { case forYou, all }

    /// App hiện 10 skill đầu của All hoặc của lĩnh vực đã chọn (src/board.ts).
    private let visibleCount = 10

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
            VStack(alignment: .leading, spacing: SR.Space.s20) {
                ScreenHeader(date: dateLine, title: "Today", summary: summaryLine,
                             trailingIcon: "teera-settings-02", trailingLabel: "Settings") { showsSettings = true }

                if store.board != nil {
                    SRFilter(options: [Filter.forYou, .all], selection: $filter) { option in
                        switch option {
                        case .forYou:
                            let n = selectedFields.count
                            return n == 0 ? "For you" : "For you · \(n) field\(n == 1 ? "" : "s")"
                        case .all: return "All"
                        }
                    }
                }

                ForEach(banners, id: \.message) { banner in
                    SRBanner(message: banner.message, tone: banner.tone)
                }

                content
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.top, SR.Space.s8)
            .padding(.bottom, SR.Space.s20)
        }
        .background(Color.sr.bgCanvas)
        .refreshable { await store.refresh() }
        // Chỉ cho bản dựng thử trên máy Mac của GitHub: mở sẵn skill đầu để chụp màn chi tiết.
        .onChange(of: store.board?.date, initial: true) { _, _ in
            if ProcessInfo.processInfo.arguments.contains("-ci-open-first-skill"), openSkill == nil {
                openSkill = store.board?.skills.first
            }
        }
        .sheet(item: $openSkill) { skill in
            if let board = store.board {
                SkillDetailView(skill: skill, board: board)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.hidden)
                    .presentationCornerRadius(SR.Radius.sheet)
                    .presentationBackground(Color.sr.bgRaised)
            }
        }
        .overlay {
            if store.phase == .failedNothingSaved {
                EmptyState(illustration: "Illustration-ConnectivityHub-Dark",
                           icon: "teera-alert-circle",
                           title: "Can’t load today’s board",
                           message: "Connect to the internet and try again. Your saved skills are still on the Saved tab.",
                           actionTitle: "Try Again") {
                    Task { await store.refresh() }
                }
                .background(Color.sr.bgCanvas)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let board = store.board {
            let visibleRows = rows(from: board)
            if visibleRows.isEmpty {
                EmptyState(icon: "teera-information-circle",
                           title: "Nothing in your fields today",
                           message: "Switch to All to see the whole board.")
                    .frame(minHeight: 320)
            } else {
                VStack(spacing: 0) {
                    BoardColumnLabel()
                    ForEach(Array(visibleRows.enumerated()), id: \.element.id) { index, skill in
                        Button { openSkill = skill } label: {
                            SkillRow(skill: skill,
                                     position: index + 1,
                                     isTop: skill.rank == 1,
                                     showsDivider: index < visibleRows.count - 1,
                                     firstDay: board.firstDay)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityHint("Opens the skill’s details")
                    }
                }
                .padding(.horizontal, SR.Space.s16)
                .padding(.vertical, SR.Space.s4)
                .srCard()
            }
        } else if store.phase == .loading {
            VStack(spacing: 0) {
                ForEach(0..<5, id: \.self) { _ in SkillRowPlaceholder() }
            }
            .padding(.horizontal, SR.Space.s16)
            .srCard()
            .accessibilityLabel("Loading today’s board")
        }
    }

    private func rows(from board: Board) -> [BoardSkill] {
        switch filter {
        case .all:
            return Array(board.skills.prefix(visibleCount))
        case .forYou:
            guard !selectedFields.isEmpty else { return Array(board.skills.prefix(visibleCount)) }
            return Array(board.skills.filter { !selectedFields.isDisjoint(with: $0.fields) }.prefix(visibleCount))
        }
    }

    // MARK: - Chữ trên đầu màn

    private var dateLine: String? {
        guard let date = store.board?.date else { return nil }
        let parse = DateFormatter()
        parse.calendar = Calendar(identifier: .gregorian)
        parse.locale = Locale(identifier: "en_US_POSIX")
        parse.dateFormat = "yyyy-MM-dd"
        guard let d = parse.date(from: date) else { return date }
        let out = DateFormatter()
        out.locale = Locale(identifier: "en_US")
        out.dateFormat = "EEEE, MMMM d"
        return out.string(from: d).uppercased()
    }

    private var summaryLine: String? {
        guard let board = store.board else {
            return store.phase == .loading ? "Loading today’s board…" : "No board on this phone yet."
        }
        let total = board.skills.count
        if board.firstDay { return "First board today · \(total) skills" }
        let newCount = board.skills.filter(\.isNew).count
        return newCount > 0 ? "\(newCount) new on your board · \(total) skills" : "\(total) skills on today’s board"
    }

    private var banners: [(message: String, tone: SRBanner.Tone)] {
        guard let board = store.board else { return [] }
        var list: [(message: String, tone: SRBanner.Tone)] = []
        if store.isOffline {
            if let savedAt = store.savedAt {
                list.append(("You’re offline. Showing the board saved at \(savedAt.formatted(date: .omitted, time: .shortened)).", .neutral))
            } else {
                list.append(("You’re offline. Showing the last board saved on this phone.", .neutral))
            }
        }
        if !board.missing.isEmpty {
            let names = board.missing.map { SourceInfo.displayName[$0.source] ?? $0.source }
            let left = max(0, SourceInfo.totalSources - board.missing.count)
            let who = names.count == 1 ? names[0] : names.dropLast().joined(separator: ", ") + " and " + names.last!
            list.append(("\(who) didn’t answer at 7:00. Scores use the other \(left) sources.", .warning))
        }
        return list
    }
}
