import SwiftUI

/// Tab Saved: skill đã lưu trong máy, mới lưu ở trên. Bấm một dòng để mở chi tiết khi skill có trên bảng hôm nay.
struct SavedView: View {
    @Environment(BoardStore.self) private var store
    @Environment(SavedSkills.self) private var saved
    @State private var openSkill: BoardSkill?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SR.Space.s20) {
                ScreenHeader(title: "Saved", summary: summary)
                if !saved.items.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(saved.items.enumerated()), id: \.element.id) { index, item in
                            let onBoard = store.board?.skills.first { $0.key == item.key }
                            Button { openSkill = onBoard } label: {
                                SavedRow(item: item, showsDivider: index < saved.items.count - 1)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PressableStyle())
                            .disabled(onBoard == nil)
                            .accessibilityHint(onBoard == nil ? "Not on today’s board" : "Opens the skill’s details")
                        }
                    }
                    .padding(.horizontal, SR.Space.s16)
                    .padding(.vertical, SR.Space.s4)
                    .srCard()
                }
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.top, SR.Space.s8)
            .padding(.bottom, SR.Space.s20)
        }
        .overlay {
            if saved.items.isEmpty {
                EmptyState(illustration: "Illustration-CloudBackup-Dark",
                           icon: "teera-library",
                           title: "Save skills to compare them later",
                           message: "Tap Save at the bottom of any skill. Saved skills stay on this phone, even offline.")
            }
        }
        .background(Color.sr.bgCanvas)
        .onChange(of: store.board?.date, initial: true) { _, _ in
            if let board = store.board { saved.refresh(from: board) }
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

    private var summary: String {
        let n = saved.items.count
        return n == 0 ? "Nothing saved yet" : "\(n) skill\(n == 1 ? "" : "s")"
    }
}

/// "SkillRank/Saved Row": tên Mono/Body, mô tả Body/MD chữ phụ, đệm 16 trên dưới, vạch ngăn subtle.
struct SavedRow: View {
    let item: SavedSkill
    var showsDivider = true

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s4) {
            Text(item.name)
                .srFont(.monoBody)
                .foregroundStyle(Color.sr.textPrimary)
            if let summary = item.summary, !summary.isEmpty {
                Text(summary)
                    .srFont(.bodyMD)
                    .foregroundStyle(Color.sr.textSecondary)
                    .multilineTextAlignment(.leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, SR.Space.s16)
        .overlay(alignment: .bottom) {
            if showsDivider { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1) }
        }
        .accessibilityElement(children: .combine)
    }
}
