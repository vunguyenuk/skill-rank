import SwiftUI

/// Tab Fields (Figma "Fields" 491:9075): mỗi lĩnh vực một dòng, đếm trên đúng bảng Today đang dùng.
/// Chạm một dòng thì mở Today đã lọc theo lĩnh vực đó. Lĩnh vực lấy từ nhãn bộ gom gắn cho skill, không đoán thêm.
struct FieldsView: View {
    @Environment(BoardStore.self) private var store
    @Environment(SavedSkills.self) private var saved
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var query = ""
    @State private var showsSettings = false
    @State private var viewportHeight: CGFloat = 0
    let onOpen: (FieldFilter) -> Void

    private struct Row: Identifiable {
        let filter: FieldFilter
        let title: String
        let dot: Color?
        let skills: [BoardSkill]
        let savedCount: Int
        var id: String { title }
    }

    /// Cùng danh sách Today hiện: bỏ skill có bên kiểm ghi "fail".
    private var boardSkills: [BoardSkill] {
        store.board?.skills.filter { !$0.hasFailedAudit } ?? []
    }

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }

    private var rows: [Row] {
        let skills = boardSkills
        let filters: [FieldFilter] = SkillField.allCases.map { .field($0) } + [.none]
        return filters.compactMap { filter -> Row? in
            let inField = skills.filter(filter.matches)
            let title: String
            let dot: Color?
            switch filter {
            case .field(let f): title = L10n.t(f.rawValue); dot = f.color
            case .none: title = L10n.t("No field yet"); dot = nil
            }
            // Nhóm chưa có lĩnh vực chỉ hiện khi bảng có skill như vậy.
            if case .none = filter, inField.isEmpty { return nil }
            let q = trimmedQuery
            if !q.isEmpty, !title.localizedCaseInsensitiveContains(q),
               !inField.contains(where: { $0.name.localizedCaseInsensitiveContains(q) }) { return nil }
            // Đếm skill đã lưu thuộc lĩnh vực này: dùng nhãn trên bảng, skill đã rời bảng thì dùng nhãn lúc lưu.
            let savedCount = saved.items.filter { item in
                if let onBoard = skills.first(where: { $0.key == item.key }) { return filter.matches(onBoard) }
                let fields = item.fields ?? []
                switch filter {
                case .field(let f): return fields.contains(f.rawValue)
                case .none: return item.fields != nil && fields.isEmpty
                }
            }.count
            return Row(filter: filter, title: title, dot: dot, skills: inField, savedCount: savedCount)
        }
    }

    var body: some View {
        NavigationStack {
            content
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(isPresented: $showsSettings) { SettingsView(backTitle: L10n.t("Fields")) }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SR.Space.s16) {
                ScreenHeader(title: L10n.t("Fields"), summary: summary,
                             trailingIcon: "teera-settings-02", trailingLabel: L10n.t("Settings"),
                             trailingAction: { showsSettings = true })
                if store.board != nil {
                    SearchField(text: $query, placeholder: L10n.t("Search skills"))
                    let list = rows
                    if list.isEmpty {
                        Text(L10n.t("No fields match."))
                            .srFont(.bodyMD)
                            .foregroundStyle(Color.sr.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, SR.Space.s20)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(list.enumerated()), id: \.element.id) { index, row in
                                FieldRow(title: row.title, dot: row.dot,
                                         topNames: topNames(row.skills),
                                         count: row.skills.count, savedCount: row.savedCount,
                                         showsDivider: index < list.count - 1) {
                                    onOpen(row.filter)
                                }
                                .accessibilityIdentifier(identifier(row.filter))
                            }
                        }
                        .padding(.horizontal, SR.Space.s16)
                        .srCard()
                    }
                } else if store.phase == .loading {
                    VStack(spacing: 0) {
                        ForEach(0..<5, id: \.self) { index in BoardLoadingRow(showsDivider: index < 4) }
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
            .padding(.horizontal, SR.Space.s20)
            .padding(.top, SR.Space.s8)
            .padding(.bottom, SR.Space.s20)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.sr.bgCanvas)
        .refreshable { await store.refresh(force: true) }
    }

    /// Ba skill đứng đầu bảng trong lĩnh vực; có gõ tìm thì ưu tiên tên khớp.
    private func topNames(_ skills: [BoardSkill]) -> [String] {
        let q = trimmedQuery
        let ordered = q.isEmpty ? skills : skills.filter { $0.name.localizedCaseInsensitiveContains(q) } + skills.filter { !$0.name.localizedCaseInsensitiveContains(q) }
        return ordered.prefix(3).map(\.name)
    }

    private func identifier(_ filter: FieldFilter) -> String {
        switch filter {
        case .field(let f): return "field-row-\(f.rawValue)"
        case .none: return "field-row-none"
        }
    }

    private var summary: String? {
        guard let board = store.board else {
            return store.phase == .loading ? L10n.t("Loading today’s board…") : L10n.t("No board on this phone yet.")
        }
        let total = boardSkills.count
        let fields = SkillField.allCases.count
        let day = SRDate.boardDay(board.date).map(SRDate.shortDay) ?? board.date
        return L10n.choose("\(day) · \(total) skills · \(fields) fields",
                           "\(day) · \(total) skill · \(fields) lĩnh vực")
    }
}

/// "SkillRank/Field Row": chấm 8, tên Title, ba skill đầu, "N saved" màu ember, số skill bên phải, mũi tên 16.
struct FieldRow: View {
    let title: String
    let dot: Color?
    let topNames: [String]
    let count: Int
    let savedCount: Int
    var showsDivider = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: SR.Space.s12) {
                Group {
                    if let dot {
                        Circle().fill(dot).frame(width: 8, height: 8)
                    } else {
                        Circle().strokeBorder(Color.sr.textSecondary, lineWidth: 1.5).frame(width: 8, height: 8)
                    }
                }
                .frame(width: 8)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: SR.Space.s4) {
                    Text(title)
                        .srFont(.titleMD)
                        .foregroundStyle(Color.sr.textPrimary)
                    if !topNames.isEmpty {
                        Text(topNames.joined(separator: ", "))
                            .srFont(.bodyMD)
                            .foregroundStyle(Color.sr.textSecondary)
                            .lineLimit(2)
                    }
                    if savedCount > 0 {
                        Text(L10n.choose("\(savedCount) saved", "\(savedCount) đã lưu"))
                            .srFont(.bodyMD)
                            .foregroundStyle(Color.sr.accentEmberText)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(count)")
                        .srFont(.titleMD)
                        .foregroundStyle(Color.sr.textPrimary)
                        .monospacedDigit()
                    Text(L10n.choose(count == 1 ? "skill" : "skills", "skill"))
                        .srFont(.bodySM)
                        .foregroundStyle(Color.sr.textSecondary)
                }
                SRIcon(name: "teera-arrow-right-01", size: 16)
                    .foregroundStyle(Color.sr.iconSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, SR.Space.s16)
            .frame(minHeight: 64)
            .overlay(alignment: .bottom) {
                if showsDivider { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint(L10n.choose("Shows these skills on Today", "Hiện các skill này ở Hôm nay"))
        .accessibilityAddTraits(.isButton)
    }

    private var accessibilityText: String {
        var parts = [title, L10n.choose("\(count) skills", "\(count) skill")]
        if savedCount > 0 { parts.append(L10n.choose("\(savedCount) saved", "\(savedCount) đã lưu")) }
        if !topNames.isEmpty { parts.append(L10n.choose("Top: ", "Đứng đầu: ") + topNames.joined(separator: ", ")) }
        return parts.joined(separator: ", ")
    }
}
