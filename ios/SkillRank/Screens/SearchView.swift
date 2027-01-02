import SwiftUI
import UIKit

/// Tab Search (Figma 605:9535, 02/01): tìm theo việc cần làm trên các skill của bảng hôm nay, lọc theo lĩnh vực.
/// Kết quả dùng cùng dòng bằng chứng với Explore. Chỉ tìm được trong các skill bộ gom đã đưa lên bảng.
struct SearchView: View {
    @Environment(BoardStore.self) private var store
    @State private var query = ""
    @State private var field: FieldFilter?
    @State private var openSkill: BoardSkill?
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SR.Space.s16) {
                    ScreenHeader(date: BoardDateLine.header(store.board), title: L10n.choose("Search", "Tìm"), summary: summary)
                    SearchField(text: $query, placeholder: L10n.t("Search skills"))
                        .focused($focused)
                    ChipRow {
                        FilterChip(label: L10n.choose("All fields", "Mọi lĩnh vực"), dot: Color.sr.textTertiary, isOn: field == nil) { field = nil }
                            .accessibilityIdentifier("search-field-all")
                        ForEach(SkillField.allCases) { f in
                            FilterChip(label: L10n.t(f.rawValue), dot: f.color, isOn: field == .field(f)) {
                                field = field == .field(f) ? nil : .field(f)
                            }
                            .accessibilityIdentifier("search-field-\(f.rawValue)")
                        }
                        FilterChip(label: L10n.t("No field yet"), dot: nil, isOn: field == FieldFilter.none) {
                            field = field == FieldFilter.none ? nil : FieldFilter.none
                        }
                        .accessibilityIdentifier("search-field-none")
                    }
                    results
                }
                .padding(.horizontal, SR.Space.s20)
                .padding(.top, SR.Space.s8)
                .padding(.bottom, SR.Space.s20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.sr.bgCanvas)
            .toolbar(.hidden, for: .navigationBar)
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
    }

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var matches: [BoardSkill] {
        guard let board = store.board else { return [] }
        return board.skills
            .filter { !$0.hasFailedAudit }
            .filter { field?.matches($0) ?? true }
            .filter { SkillSearch.matches($0, query: trimmed) }
            .sorted { $0.rank < $1.rank }
    }

    private var summary: String? {
        guard let board = store.board else {
            return store.phase == .loading ? L10n.t("Loading today’s board…") : L10n.t("No board on this phone yet.")
        }
        let n = matches.count
        if trimmed.isEmpty, field != nil {
            return L10n.choose("\(n) skill\(n == 1 ? "" : "s") in this field on today’s board", "\(n) skill thuộc lĩnh vực này trong bảng hôm nay")
        }
        if trimmed.isEmpty {
            return L10n.choose("Search by what you want to do · \(board.skills.count) skills on today’s board",
                               "Tìm theo việc bạn cần làm · \(board.skills.count) skill trong bảng hôm nay")
        }
        return L10n.choose("\(n) skill\(n == 1 ? "" : "s") match \"\(trimmed)\"", "\(n) skill khớp \"\(trimmed)\"")
    }

    @ViewBuilder
    private var results: some View {
        if store.board != nil {
            let rows = matches
            if rows.isEmpty {
                Text(L10n.t("No skills on today’s board match."))
                    .srFont(.bodyMD)
                    .foregroundStyle(Color.sr.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, SR.Space.s20)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, skill in
                        Button {
                            focused = false
                            openSkill = skill
                        } label: {
                            EvidenceSkillRow(skill: skill,
                                             metric: skill.gainBasis == "installs"
                                                ? L10n.choose("+\(ScoreText.grouped(Int(skill.gain))) installs", "+\(ScoreText.grouped(Int(skill.gain))) lượt cài")
                                                : nil,
                                             showsDivider: index < rows.count - 1)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityHint(L10n.t("Opens the skill’s details"))
                        .accessibilityIdentifier("search-skill-\(skill.key)")
                    }
                }
            }
            Text(L10n.choose("Search covers the skills on today’s board only.", "Chỉ tìm trong các skill có trên bảng hôm nay."))
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textTertiary)
        } else if store.phase == .loading {
            ProgressView().frame(maxWidth: .infinity, minHeight: 120)
                .accessibilityLabel(L10n.t("Loading today’s board"))
        } else {
            EmptyState(icon: "teera-alert-circle",
                       title: L10n.t("Can’t load today’s board"),
                       message: L10n.choose("Connect to the internet and try again.", "Hãy kết nối mạng rồi thử lại."),
                       actionTitle: L10n.t("Try Again")) {
                Task { await store.refresh(force: true) }
            }
            .frame(minHeight: 320)
        }
    }
}
