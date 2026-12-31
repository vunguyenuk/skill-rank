import SwiftUI

/// Màn "How the hot score works" (Figma 284:4021, Vu duyệt 31/12), mở từ dòng tóm tắt của Today.
/// Ví dụ lấy đúng skill đứng đầu bảng đang xem; các mức quy đổi tính từ chính công thức của bộ gom (src/score.ts).
struct HotScoreExplainer: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(BoardStore.self) private var store

    /// Một phần của điểm: màu và icon như Figma.
    struct PartStyle {
        let id: String
        let icon: String
        let tint: Color
        /// Màu chữ của số điểm: tối giữ màu cũ, sáng dùng bản đậm hơn cho dễ đọc (Figma Score Part 544:1898, Mode=Light).
        var valueTint: Color { HotScoreExplainer.valueTint(id) }
        let title: String
        let detail: String
        /// Ví dụ quy đổi ở chân ô: lượng bên trái, điểm bên phải (Figma 534:4).
        let quantity: String
        let points: Double
    }

    static var styles: [PartStyle] {
        [
            PartStyle(id: "growth", icon: "hi-score-install", tint: Color.sr.accentEmber, title: L10n.t("Install growth"),
                      detail: L10n.t("New installs on skills.sh since yesterday"),
                      quantity: L10n.choose("1,000 installs", "1,000 lượt cài"), points: log1p(1000)),
            PartStyle(id: "talk", icon: "hi-score-talk", tint: Color.sr.spaceSky, title: L10n.t("Talked about"),
                      detail: L10n.t("Hacker News and Stack Overflow activity, last 24 h"),
                      quantity: L10n.choose("100 in total", "Tổng 100"), points: 0.5 * log1p(100)),
            PartStyle(id: "kept", icon: "hi-score-commit", tint: Color.sr.spaceMint, title: L10n.t("Kept up to date"),
                      detail: L10n.t("Days with code changes in the last 7"),
                      quantity: L10n.choose("7 of 7 days", "7/7 ngày"), points: 1),
            PartStyle(id: "listed", icon: "hi-score-list", tint: Color.sr.spaceViolet, title: L10n.t("Listed in many places"),
                      detail: L10n.t("Skill lists that include it, after the first"),
                      quantity: L10n.choose("Each list", "Mỗi danh sách"), points: 0.25),
        ]
    }

    static func valueTint(_ id: String) -> Color {
        switch id {
        case "growth": return Color(dark: 0xFA681D, light: 0xBF4508)
        case "talk": return Color(dark: 0x7DD3FC, light: 0x006BA8)
        case "kept": return Color(dark: 0x6EE7B7, light: 0x00804F)
        default: return Color(dark: 0xA78BFA, light: 0x6645D9)
        }
    }

    /// Luôn hai chữ số sau dấu chấm, như Figma: +6.91, +1.00.
    static func rate(_ value: Double) -> String {
        "+" + String(format: "%.2f", value)
    }

    private var example: (skill: BoardSkill, board: Board)? {
        guard let board = store.board, let top = board.skills.first(where: { !$0.hasFailedAudit }) else { return nil }
        return (top, board)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SR.Space.s20) {
                VStack(alignment: .leading, spacing: SR.Space.s8) {
                    Text(L10n.t("How the hot score works"))
                        .srFont(.headingH3)
                        .foregroundStyle(Color.sr.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(L10n.t("Updated every morning at 7:00 from public sources"))
                        .srFont(.bodyMD)
                        .foregroundStyle(Color.sr.textSecondary)
                }
                Text(L10n.t("Four parts add up to the score. A higher score means more is happening around the skill today."))
                    .srFont(.bodyLG)
                    .foregroundStyle(Color.sr.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let example { ExampleScoreCard(skill: example.skill, board: example.board) }
                VStack(alignment: .leading, spacing: SR.Space.s8) {
                    Text(L10n.t("The 4 parts"))
                        .srFont(.titleMD)
                        .foregroundStyle(Color.sr.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    // Figma 534:4 (31/12): lưới 2×2, mỗi phần một ô.
                    LazyVGrid(columns: partColumns, spacing: SR.Space.s12) {
                        ForEach(Self.styles, id: \.id) { part in PartTile(part: part) }
                    }
                }
                Text(L10n.t("Very large counts are scaled down so one skill cannot take over the board. A source that fails adds nothing, and SkillRank never guesses a number."))
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, SR.Space.s20)
            .padding(.bottom, SR.Space.s20)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) {
            ZStack(alignment: .top) {
                Capsule().fill(Color.sr.borderStrong).frame(width: 36, height: 5).padding(.top, 6)
                    .accessibilityHidden(true)
                HStack {
                    Spacer()
                    Button(L10n.t("Done")) { dismiss() }
                        .srFont(.labelMD)
                        .foregroundStyle(Color.sr.textPrimary)
                        .padding(.horizontal, SR.Space.s20)
                        .frame(minHeight: SR.Size.controlLg)
                }
            }
            .frame(minHeight: 44)
            .frame(maxWidth: .infinity)
            .background(Color.sr.bgRaised)
        }
        .background(Color.sr.bgRaised)
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var partColumns: [GridItem] {
        let item = GridItem(.flexible(), spacing: SR.Space.s12, alignment: .top)
        return dynamicTypeSize.isAccessibilitySize ? [item] : [item, item]
    }

    /// Một ô của lưới: icon 40 tô màu phần đó, tên, giải thích, đường kẻ, ví dụ quy đổi ở chân ô.
    private struct PartTile: View {
        let part: PartStyle

        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                Image(part.icon)
                    .renderingMode(.template)
                    .resizable()
                    .frame(width: 20, height: 20)
                    .foregroundStyle(part.tint)
                    .frame(width: 40, height: 40)
                    .background(part.tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)
                    .padding(.bottom, SR.Space.s16)
                Text(part.title)
                    .srFont(.titleMD)
                    .foregroundStyle(Color.sr.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(part.detail)
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, SR.Space.s8)
                Spacer(minLength: SR.Space.s16)
                Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
                HStack(alignment: .firstTextBaseline) {
                    Text(part.quantity)
                        .srFont(.monoBody)
                        .foregroundStyle(Color.sr.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: SR.Space.s4)
                    Text(HotScoreExplainer.rate(part.points))
                        .srFont(.labelMD)
                        .foregroundStyle(part.valueTint)
                        .monospacedDigit()
                }
                .padding(.top, SR.Space.s12)
            }
            .padding(SR.Space.s16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .srCard()
            .accessibilityElement(children: .combine)
        }
    }
}

/// Thẻ ví dụ: skill đứng đầu bảng, điểm, thanh chia theo 4 phần, số thật đổi ra điểm.
struct ExampleScoreCard: View {
    let skill: BoardSkill
    let board: Board

    private struct Piece: Identifiable {
        let id: String
        let tint: Color
        let raw: String
        let points: Double
    }

    private var pieces: [Piece] {
        let parts = ScoreParts.parts(for: skill, board: board)
        let values = ScoreParts.rounded(parts, total: skill.score)
        let styles = HotScoreExplainer.styles
        return parts.enumerated().map { i, part in
            Piece(id: part.id, tint: styles.first { $0.id == part.id }?.tint ?? Color.sr.textSecondary,
                  raw: raw(part.id), points: values[i])
        }
    }

    private func raw(_ id: String) -> String {
        switch id {
        case "growth":
            let n = ScoreText.grouped(Int(skill.gain))
            return skill.installs == nil ? L10n.choose("+\(n) stars", "+\(n) sao") : L10n.choose("+\(n) installs", "+\(n) lượt cài")
        case "talk":
            // Bộ gom cộng bài đăng, lượt bình chọn và bình luận (discussion), nên ghi tổng đó, không ghi số bài.
            let n = ScoreText.grouped(Int(skill.discussion.rounded()))
            return L10n.choose("\(n) in total", "Tổng \(n)")
        case "kept":
            return L10n.choose("\(min(7, skill.prDays7d)) of 7 days", "\(min(7, skill.prDays7d))/7 ngày")
        default:
            return L10n.choose("\(skill.sources.count) list\(skill.sources.count == 1 ? "" : "s")", "\(skill.sources.count) danh sách")
        }
    }

    private var zeroNote: String? {
        let zero = pieces.filter { $0.points <= 0 }.map(\.id)
        guard !zero.isEmpty else { return nil }
        let names: [String: (String, String)] = [
            "growth": ("no install growth", "không có lượt cài mới"),
            "talk": ("no posts", "không có bài viết"),
            "kept": ("no code changes", "không có thay đổi code"),
            "listed": ("no lists", "không có danh sách"),
        ]
        let words = zero.compactMap { names[$0] }.map { L10n.choose($0.0, $0.1) }
        guard let first = words.first else { return nil }
        let joined = words.count == 1 ? first : words.dropLast().joined(separator: ", ") + L10n.choose(" and ", " và ") + words.last!
        return L10n.choose("\(joined.prefix(1).uppercased() + joined.dropFirst()) counted that day",
                           "\(joined.prefix(1).uppercased() + joined.dropFirst()) trong ngày đó")
    }

    var body: some View {
        let shown = pieces.filter { $0.points > 0 }
        VStack(alignment: .leading, spacing: SR.Space.s12) {
            Text(skill.name)
                .srFont(.monoBody)
                .foregroundStyle(Color.sr.textSecondary)
            HStack(alignment: .lastTextBaseline) {
                Text(ScoreText.number(skill.score, places: 3))
                    .srFont(.numberHero)
                    .foregroundStyle(Color.sr.textPrimary)
                    .monospacedDigit()
                Spacer(minLength: SR.Space.s8)
                Text(L10n.choose("\(dayLabel) board", "Bảng \(dayLabel)"))
                    .srFont(.monoBody)
                    .foregroundStyle(Color.sr.textSecondary)
            }
            GeometryReader { g in
                let total = max(shown.reduce(0) { $0 + $1.points }, 0.001)
                let gap: CGFloat = 4
                let usable = max(0, g.size.width - gap * CGFloat(max(0, shown.count - 1)))
                HStack(spacing: gap) {
                    ForEach(shown) { piece in
                        Capsule().fill(piece.tint)
                            .frame(width: max(4, usable * piece.points / total))
                    }
                }
            }
            .frame(height: 8)
            .accessibilityHidden(true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SR.Space.s12) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, piece in
                        if index > 0 { Spacer(minLength: 0) }
                        pieceText(piece)
                    }
                }
                VStack(alignment: .leading, spacing: SR.Space.s4) {
                    ForEach(shown) { pieceText($0) }
                }
            }
            if let zeroNote {
                Text(zeroNote)
                    .srFont(.monoBody)
                    .foregroundStyle(Color.sr.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(SR.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .srCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.choose("Example: \(skill.name), hot score \(ScoreText.number(skill.score, places: 3))",
                                        "Ví dụ: \(skill.name), điểm xu hướng \(ScoreText.number(skill.score, places: 3))")
                            + accessibilityParts)
    }

    /// VoiceOver đọc đúng như thẻ hiện: từng phần có điểm, rồi câu về các phần bằng 0.
    private var accessibilityParts: String {
        let shown = pieces.filter { $0.points > 0 }
            .map { "\($0.raw), +\(ScoreText.number($0.points, places: 3))" }
        return (shown + [zeroNote].compactMap { $0 }).map { ". " + $0 }.joined()
    }

    private func pieceText(_ piece: Piece) -> some View {
        Text("\(piece.raw) → +\(ScoreText.number(piece.points, places: 3))")
            .srFont(.monoBody)
            .foregroundStyle(HotScoreExplainer.valueTint(piece.id))
            .lineLimit(1)
    }

    private var dayLabel: String {
        SRDate.boardDay(board.date).map(SRDate.shortDay) ?? board.date
    }
}
