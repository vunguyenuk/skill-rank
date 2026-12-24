import SwiftUI

/// "Saved · Compare" (Figma 197:15046): hai skill đã lưu cho lời khuyên giống nhau, đặt cạnh nhau với
/// số thật trên bảng hôm nay. Bấm "Keep …" thì giữ skill đó và bỏ lưu skill kia (có Undo ở tab Saved).
struct CompareView: View {
    let first: SavedSkill
    let second: SavedSkill
    let shared: [String]
    let onKeep: (_ keep: SavedSkill, _ drop: SavedSkill) -> Void

    @Environment(BoardStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SR.Space.s20) {
                BackButton(title: "Saved") { dismiss() }
                ScreenHeader(title: "Compare",
                             summary: "Both cover \(Overlap.list(shared)). Keep one so they don’t give clashing advice.")
                VStack(spacing: 0) {
                    block(first, other: second, showsDivider: true)
                    block(second, other: first, showsDivider: false)
                }
                .padding(.horizontal, SR.Space.s16)
                .padding(.vertical, SR.Space.s4)
                .srCard()
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.top, SR.Space.s8)
            .padding(.bottom, SR.Space.s20)
        }
        .background(Color.sr.bgCanvas)
        .toolbar(.hidden, for: .navigationBar)
        // "On board since" lấy từ history.json; tải khi cần, mỗi ngày một lần.
        .task { await store.loadHistoryIfNeeded() }
    }

    private func block(_ item: SavedSkill, other: SavedSkill, showsDivider: Bool) -> some View {
        let onBoard = store.board?.skills.first { $0.key == item.key }
        return VStack(alignment: .leading, spacing: SR.Space.s8) {
            HStack(alignment: .firstTextBaseline, spacing: SR.Space.s8) {
                Text(item.name)
                    .srFont(.monoBody)
                    .foregroundStyle(Color.sr.textPrimary)
                if let publisher = onBoard?.publisher ?? item.publisher {
                    Text("by \(publisher)")
                        .srFont(.bodySM)
                        .foregroundStyle(Color.sr.textSecondary)
                }
            }
            if let summary = onBoard?.description ?? item.summary, !summary.isEmpty {
                Text(summary)
                    .srFont(.bodyMD)
                    .foregroundStyle(Color.sr.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(alignment: .top, spacing: SR.Space.s16) {
                stat(onBoard.map { ScoreText.number($0.score, places: 3) } ?? "—", "Hot today")
                stat(onBoard?.size.map { ScoreText.grouped($0.words) } ?? "—", "Words")
                stat(onBoardSince(item.key, onBoard: onBoard != nil), "On board since")
            }
            SRButton(title: "Keep \(item.name)", icon: "teera-tick-02", style: .secondary, fullWidth: true) {
                UISelectionFeedbackGenerator().selectionChanged()
                onKeep(item, other)
                dismiss()
            }
            .accessibilityHint("Removes \(other.name) from Saved")
        }
        .padding(.vertical, SR.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) {
            if showsDivider { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1) }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: SR.Space.s4) {
            Text(value)
                .srFont(.titleMD)
                .foregroundStyle(Color.sr.textPrimary)
                .monospacedDigit()
            Text(label)
                .srFont(.bodySM)
                .foregroundStyle(Color.sr.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    /// Ngày đầu tiên skill có trên bảng trong 30 ngày của history.json; chưa có tệp thì dùng ngày bảng hôm nay.
    private func onBoardSince(_ key: String, onBoard: Bool) -> String {
        let first = store.historyForBoard?.skills[key]?.keys.min() ?? (onBoard ? store.board?.date : nil)
        guard let first else { return "—" }
        let parse = DateFormatter()
        parse.locale = Locale(identifier: "en_US_POSIX")
        parse.timeZone = .gmt
        parse.dateFormat = "yyyy-MM-dd"
        guard let date = parse.date(from: first) else { return first }
        let show = DateFormatter()
        show.locale = Locale(identifier: "en_US")
        show.timeZone = .gmt
        show.dateFormat = "MMM d"
        return show.string(from: date)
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
