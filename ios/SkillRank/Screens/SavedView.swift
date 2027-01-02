import SwiftUI

/// Tab Saved: skill đã lưu trong máy, mới lưu ở trên. Bấm một dòng để mở chi tiết khi skill có trên bảng hôm nay.
struct SavedView: View {
    @Environment(BoardStore.self) private var store
    @Environment(SavedSkills.self) private var saved
    @State private var openSkill: BoardSkill?
    @State private var undoStack: [(item: SavedSkill, index: Int)] = []
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @State private var undoTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var query = ""
    @State private var viewportHeight: CGFloat = 0
    @State private var comparing = false
    @State private var compareSource: SavedSkill?
    @State private var selectedPair: (SavedSkill, SavedSkill, shared: [String])?

    /// Hai skill đã lưu có nhiều từ chung nhất (Data/Overlap.swift); không có cặp nào thì không hiện gợi ý.
    private var overlap: (SavedSkill, SavedSkill, shared: [String])? { Overlap.bestPair(in: saved.items) }

    /// Lọc theo chữ gõ (tên và mô tả). Lọc theo lĩnh vực nằm ở tab Fields, không lặp ở đây (Vu 30/12).
    private var shown: [SavedSkill] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return saved.items.filter { item in
            q.isEmpty || item.name.localizedCaseInsensitiveContains(q)
                || (item.summary ?? "").localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        NavigationStack {
            list
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(isPresented: $comparing) {
                    if let pair = selectedPair {
                        CompareView(first: pair.0, second: pair.1, shared: pair.shared) { _, drop in
                            remove(drop)
                        }
                    }
                }
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SR.Space.s20) {
                ScreenHeader(title: L10n.choose("Watch", "Theo dõi"), summary: summary)
                if saved.items.isEmpty {
                    EmptyState(illustration: "Illustration-SavedSkills",
                               icon: "teera-library",
                               title: L10n.choose("Save skills to watch them", "Lưu skill để theo dõi"),
                               message: L10n.choose("Tap Save at the bottom of any skill. SkillRank checks each saved skill’s SKILL.md every morning and tells you when a new version adds terminal commands or tool permissions.",
                                                    "Bấm Lưu ở cuối trang skill. Mỗi sáng SkillRank xem SKILL.md của skill đã lưu và báo khi bản mới thêm lệnh terminal hay quyền công cụ."))
                        .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? 420 : max(420, viewportHeight * 0.80))
                } else {
                    SearchField(text: $query, placeholder: L10n.choose("Search watched skills", "Tìm skill đang theo dõi"))
                    if let pair = overlap {
                        CompareHint(first: pair.0, second: pair.1) {
                            selectedPair = pair
                            comparing = true
                        }
                    }
                    if shown.isEmpty {
                        Text(L10n.t("No saved skills match."))
                            .srFont(.bodyMD)
                            .foregroundStyle(Color.sr.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, SR.Space.s20)
                    } else {
                    VStack(spacing: 0) {
                        ForEach(Array(shown.enumerated()), id: \.element.id) { index, item in
                            let notice = store.board?.safetyNotice(for: item.key)
                            let onBoard = store.board?.skills.first { $0.key == item.key }
                            let canOpen = onBoard != nil && notice == nil
                            HStack(spacing: SR.Space.s4) {
                                if canOpen {
                                    Button { openSkill = onBoard } label: {
                                        SavedRow(item: item, opens: true, showsDivider: false,
                                                 safetyNotice: notice, missingFromBoard: false,
                                                 hasNewVersion: Self.hasNewVersion(item, onBoard),
                                                 boardSkill: onBoard)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(PressableStyle())
                                    .accessibilityIdentifier("saved-row-\(item.key)")
                                    .accessibilityHint(L10n.t("Opens the skill’s details"))
                                } else {
                                    SavedRow(item: item, opens: false, showsDivider: false,
                                             safetyNotice: notice, missingFromBoard: onBoard == nil,
                                             hasNewVersion: Self.hasNewVersion(item, onBoard),
                                             boardSkill: onBoard)
                                }
                                Menu {
                                    if saved.items.count > 1 {
                                        Button { selectedPair = nil; compareSource = item } label: {
                                            Label(L10n.choose("Compare with…", "So sánh với…"), systemImage: "arrow.left.arrow.right")
                                        }
                                    }
                                    Button(role: .destructive) { remove(item) } label: {
                                        Label(L10n.t("Remove from Saved"), systemImage: "trash")
                                    }
                                } label: {
                                    Image(systemName: "ellipsis")
                                        .foregroundStyle(Color.sr.iconSecondary)
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .accessibilityLabel(L10n.choose("Actions for \(item.name)", "Thao tác cho \(item.name)"))
                                .accessibilityIdentifier("saved-actions-\(item.key)")
                            }
                            .overlay(alignment: .bottom) {
                                if index < shown.count - 1 {
                                    Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
                                }
                            }
                            .accessibilityAction(named: Text(L10n.t("Remove from Saved"))) { remove(item) }
                        }
                    }
                    }
                }
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.top, SR.Space.s8)
            .padding(.bottom, SR.Space.s20)
        }
        // Keep illustrated empty states vertically centered in the available content area.
        // At accessibility sizes, retain natural expansion/scrolling rather than enforcing a large minimum.
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let undo = undoStack.last {
                let message = undoStack.count == 1 ? L10n.choose("Removed \(undo.item.name)", "Đã xóa \(undo.item.name)") : L10n.choose("\(undoStack.count) skills removed", "Đã xóa \(undoStack.count) skill")
                SRToast(message: message, actionTitle: L10n.t("Undo")) { restoreLast() }
                    .padding(.horizontal, SR.Space.s20)
                    .padding(.bottom, SR.Space.s12)
                    .accessibilityAction(named: Text(L10n.t("Dismiss undo"))) { clearUndo() }
                    .transition(reduceMotion ? .identity : .offset(y: 8).combined(with: .opacity))
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.sr.bgCanvas)
        .onChange(of: store.board?.revision, initial: true) { _, _ in
            if let board = store.board { saved.refresh(from: board) }
            seedForCI()
        }
        .sheet(item: $compareSource, onDismiss: {
            if selectedPair != nil && !comparing { comparing = true }
        }) { source in
            NavigationStack {
                List {
                    Section {
                        comparePickerRow(source)
                    } header: {
                        Text(L10n.choose("Selected skill", "Skill đã chọn")).srFont(.monoLabel)
                    }
                    Section {
                        ForEach(saved.items.filter { $0.key != source.key }) { other in
                            Button {
                                let shared = Overlap.words(source).intersection(Overlap.words(other)).sorted()
                                selectedPair = (source, other, shared: shared)
                                compareSource = nil
                            } label: {
                                HStack(spacing: SR.Space.s12) {
                                    comparePickerRow(other)
                                    Spacer(minLength: 0)
                                    SRIcon(name: "teera-arrow-right-01").foregroundStyle(Color.sr.iconSecondary)
                                }
                                .frame(minHeight: SR.Size.controlLg)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityIdentifier("compare-with-\(other.key)")
                        }
                    } header: {
                        Text(L10n.choose("Choose another saved skill", "Chọn skill đã lưu khác")).srFont(.monoLabel)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .background(Color.sr.bgCanvas)
                .navigationTitle(L10n.choose("Compare with", "So sánh với"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(L10n.t("Cancel")) { compareSource = nil }
                    }
                }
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
    }

    private func comparePickerRow(_ item: SavedSkill) -> some View {
        VStack(alignment: .leading, spacing: SR.Space.s4) {
            Text(item.name).srFont(.titleMD).foregroundStyle(Color.sr.textPrimary)
            if let publisher = item.publisher, !publisher.isEmpty {
                Text(publisher).srFont(.bodySM).foregroundStyle(Color.sr.textSecondary)
            }
            if let field = item.fields?.first.flatMap(SkillField.init(rawValue:)) {
                HStack(spacing: SR.Space.s6) {
                    Circle().fill(field.color).frame(width: 8, height: 8).accessibilityHidden(true)
                    Text(L10n.t(field.rawValue)).srFont(.bodySM).foregroundStyle(Color.sr.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Chỉ bản dựng thử trên máy Mac của GitHub: lưu sẵn hai skill trên bảng có nhiều từ chung nhất,
    /// để chụp được gợi ý "Compare them" và màn Compare với số thật của bảng hôm nay.
    private func seedForCI() {
        let opensCompare = BoardStore.captureFlag("-ci-saved-compare")
        guard (opensCompare || BoardStore.captureFlag("-ci-saved-hint")), !comparing,
              let board = store.board else { return }
        if saved.items.isEmpty {
            let asSaved = board.skills.map { SavedSkill(key: $0.key, name: $0.name, publisher: $0.publisher,
                                                        summary: $0.description, savedAt: Date(), fields: $0.fields) }
            guard let pair = Overlap.bestPair(in: asSaved) else { return }
            for key in [pair.1.key, pair.0.key] {
                if let skill = board.skills.first(where: { $0.key == key }) { saved.add(skill) }
            }
        }
        // Lần mở sau (đã lưu sẵn từ lần trước) vẫn mở màn Compare để chụp phần dưới.
        guard opensCompare, overlap != nil else { return }
        Task {
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            guard let pair = overlap else { return }
            selectedPair = pair
            comparing = true
        }
    }

    private func remove(_ item: SavedSkill) {
        guard let removed = saved.remove(item.key) else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { undoStack.append(removed) }
        UIAccessibility.post(notification: .announcement, argument: L10n.choose("Removed \(removed.item.name). Undo available.", "Đã xóa \(removed.item.name). Có thể hoàn tác."))
        restartUndoTimer()
    }

    private func restoreLast() {
        guard let undo = undoStack.last else { return }
        saved.restore(undo.item, at: undo.index)
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { _ = undoStack.popLast() }
        UIAccessibility.post(notification: .announcement, argument: L10n.choose("Restored \(undo.item.name)", "Đã khôi phục \(undo.item.name)"))
        restartUndoTimer()
    }

    private func clearUndo() {
        undoTask?.cancel()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { undoStack.removeAll() }
    }

    private func restartUndoTimer() {
        undoTask?.cancel()
        guard !undoStack.isEmpty, !voiceOverEnabled else { return }
        undoTask = Task {
            // A removal is destructive; leave enough time for another menu interaction,
            // including users with slower motor input. VoiceOver retains Undo until dismissed.
            do { try await Task.sleep(for: .seconds(30)) } catch { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { undoStack.removeAll() }
        }
    }

    private var summary: String {
        let n = saved.items.count
        guard n > 0 else { return L10n.t("Nothing saved yet") }
        let base = L10n.choose("\(n) skill\(n == 1 ? "" : "s")", "\(n) skill")
        let onBoard = saved.items.compactMap { item in store.board?.skills.first { $0.key == item.key } }
        let updated = saved.items.filter { item in
            Self.hasNewVersion(item, store.board?.skills.first { $0.key == item.key })
        }.count
        if updated > 0 {
            return base + L10n.choose(" · \(updated) \(updated == 1 ? "has" : "have") a new SKILL.md", " · \(updated) có SKILL.md mới")
        }
        // Chỉ nói "đang kiểm hằng ngày" khi bảng thật sự có bản SKILL.md của skill đã lưu.
        if onBoard.contains(where: { $0.skillMd != nil || !$0.versions.isEmpty }) {
            return base + L10n.choose(" · SKILL.md checked every day at 7:00", " · SKILL.md được kiểm mỗi ngày lúc 7:00")
        }
        return base + L10n.choose(" · version checks start at the next 7:00 run", " · kiểm phiên bản bắt đầu từ lần chạy 7:00 tới")
    }

    /// Có bản mới khi SKILL.md có bản được thấy lần đầu sau ngày lưu (sổ phiên bản của bộ gom, 02/01).
    static func hasNewVersion(_ item: SavedSkill, _ skill: BoardSkill?) -> Bool {
        Evidence.hasNewVersion(savedAt: item.operation, skill: skill)
    }
}

/// "SkillRank/Saved Row": tên Mono/Body, mô tả Body/MD chữ phụ, đệm 16 trên dưới, vạch ngăn subtle.
struct SavedRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let item: SavedSkill
    var opens = true
    var showsDivider = true
    var safetyNotice: SafetyNotice? = nil
    var missingFromBoard = false
    /// Thư mục skill trên GitHub có lần sửa sau lúc lưu (số thật từ bộ gom, không đoán).
    var hasNewVersion = false
    /// Skill trên bảng hôm nay (nil khi không có): lĩnh vực theo nhãn của bộ gom và hạng hôm nay.
    var boardSkill: BoardSkill? = nil

    var body: some View {
        HStack(spacing: SR.Space.s12) {
            text
            if opens {
                SRIcon(name: "teera-arrow-right-01", size: 16)
                    .foregroundStyle(Color.sr.iconSecondary)
            }
        }
        .padding(.vertical, SR.Space.s16)
        .overlay(alignment: .bottom) {
            if showsDivider { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1) }
        }
        .accessibilityElement(children: .combine)
    }

    /// Figma Watch 606:8583: chỉ lĩnh vực; skill không có trên bảng hôm nay thì nói rõ (không hiện số hạng).
    private var boardText: String? {
        boardSkill == nil ? L10n.t("Not on today's board") : nil
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: SR.Space.s4) {
            // Figma Saved Row (31/12): nhãn New version ngay sau tên, mô tả có cả bề ngang.
            HStack(spacing: SR.Space.s8) {
                Text(item.name)
                    .srFont(.titleMD)
                    .foregroundStyle(Color.sr.textPrimary)
                if hasNewVersion { NewVersionBadge() }
            }
            // Figma Saved Row (31/12): lĩnh vực theo nhãn bộ gom, rồi "· #N today" hoặc "· Not on today's board".
            let field = (boardSkill?.fields ?? item.fields ?? []).lazy.compactMap(SkillField.init(rawValue:)).first
            if field != nil || boardText != nil {
            HStack(spacing: SR.Space.s6) {
                if let field {
                    Circle().fill(field.color).frame(width: 8, height: 8).accessibilityHidden(true)
                }
                Text([field.map { L10n.t($0.rawValue) }, boardText].compactMap { $0 }.joined(separator: " · "))
                    .srFont(.captionRegular)
                    .foregroundStyle(Color.sr.textSecondary)
            }
            }
            if let notice = safetyNotice {
                Label(L10n.choose("Safety warning · \(notice.riskyResults.map { "\($0.provider): \($0.status.uppercased())" }.joined(separator: ", "))", "Cảnh báo an toàn · \(notice.riskyResults.map { "\($0.provider): \($0.status.uppercased())" }.joined(separator: ", "))"),
                      systemImage: "exclamationmark.triangle.fill")
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.statusWarningText)
                    .multilineTextAlignment(.leading)
                Text(L10n.choose("Last reported \(String(notice.observedAt.prefix(10))) · Review before use.", "Báo cáo ngày \(String(notice.observedAt.prefix(10))) · Kiểm tra trước khi dùng."))
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
            } else if missingFromBoard {
                Text(L10n.t("Current safety status unknown"))
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
            }
            if let summary = item.summary, !summary.isEmpty {
                Text(summary)
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
                    .multilineTextAlignment(.leading)
                    // Figma's compact list previews; keep the entire description
                    // where detail is unavailable or accessibility sizes need it.
                    .lineLimit(opens && !dynamicTypeSize.isAccessibilitySize ? 2 : nil)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Nhãn "New version" trên dòng Saved: chấm xám, chữ nhỏ, nền viên thuốc.
struct NewVersionBadge: View {
    var body: some View {
        HStack(spacing: SR.Space.s6) {
            Circle().fill(Color.sr.textTertiary).frame(width: 6, height: 6).accessibilityHidden(true)
            Text(L10n.t("New version"))
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Color.sr.bgMuted, in: Capsule())
        .fixedSize()
    }
}

/// Ô tìm trong Saved: cao 44, bo 12, nền subtle, viền default, icon search-01 của Teera.
struct SearchField: View {
    @Binding var text: String
    let placeholder: String

    var body: some View {
        HStack(spacing: 10) {
            SRIcon(name: "teera-search-01", size: 16)
                .foregroundStyle(Color.sr.textTertiary)
                .accessibilityHidden(true)
            TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(Color.sr.textTertiary))
                .srFont(.bodyMD)
                .foregroundStyle(Color.sr.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .accessibilityLabel(placeholder)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.sr.textTertiary)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(L10n.t("Clear search"))
                .padding(.trailing, -14)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: SR.Size.controlLg)
        .background(Color.sr.bgSubtle, in: RoundedRectangle(cornerRadius: SR.Radius.lg))
        .overlay(RoundedRectangle(cornerRadius: SR.Radius.lg).stroke(Color.sr.borderDefault, lineWidth: 1))
    }
}

/// Hàng chip cuộn ngang, tràn ra sát mép màn.
struct ChipRow<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: SR.Space.s8) { content }
                .padding(.horizontal, SR.Space.s20)
        }
        .padding(.horizontal, -SR.Space.s20)
    }
}

/// "SkillRank/Filter Chip": cao 36, bo tròn, đệm 12/14, chấm 8 tùy chọn, chữ Body/SM.
struct FilterChip: View {
    let label: String
    let dot: Color?
    var count: Int? = nil
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button {
            UISelectionFeedbackGenerator().selectionChanged()
            action()
        } label: {
            HStack(spacing: SR.Space.s8) {
                if let dot { Circle().fill(dot).frame(width: 8, height: 8) }
                Text(label)
                    .srFont(isOn ? .bodySMMedium : .bodySM)
                    .foregroundStyle(isOn ? Color.sr.textPrimary : Color.sr.textSecondary)
                // Figma 30/12: số skill của nút lọc, chữ đơn cách 12/18, màu phụ.
                if let count {
                    Text("\(count)")
                        .srFont(.monoBodyLoose)
                        .foregroundStyle(Color.sr.textSecondary)
                        .monospacedDigit()
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, 14)
            .padding(.vertical, SR.Space.s4)
            .frame(minHeight: 36)
            .background(isOn ? Color.sr.bgSubtle : Color.sr.bgCanvas, in: Capsule())
            .overlay(Capsule().strokeBorder(isOn ? Color.sr.borderDefault : Color.sr.borderSubtle, lineWidth: 1))
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(count.map { L10n.choose("\(label), \($0) skills", "\(label), \($0) skill") } ?? label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
