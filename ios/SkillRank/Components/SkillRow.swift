import SwiftUI

/// Dòng skill trên bảng, theo component "Skill row" trong Figma:
/// huy chương hạng (28) · khối skill · cột số · mũi tên, cách nhau 12, đệm trên dưới 16.
struct SkillRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let skill: BoardSkill
    /// Vị trí trong danh sách đang xem (01, 02…).
    let position: Int
    var showsDivider = true
    /// Bảng đầu tiên: chưa có hôm qua để so hạng.
    var firstDay = false
    /// Màn chào (Figma) không có dòng thay đổi hạng dưới điểm.
    var showsChange = true
    /// Thẻ gợi ý lần đầu gắn vào điểm (dòng đầu) và nhãn chưa kiểm an toàn (dòng chưa kiểm đầu tiên).
    var scoreTip: Binding<Bool>?
    var badgeTip: Binding<Bool>?
    var onScoreTip: () -> Void = {}
    var onBadgeTip: () -> Void = {}
    var onScoreTipDismiss: () -> Void = {}
    var onBadgeTipDismiss: () -> Void = {}

    /// Cao của dòng tên (Title/LG 20/28): hạng, điểm và mũi tên canh giữa theo dòng này.
    private let nameLine: CGFloat = 28
    private var usesStackedLayout: Bool { dynamicTypeSize > .large }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                if usesStackedLayout {
                    VStack(alignment: .leading, spacing: SR.Space.s8) {
                        RankMedal(rank: position)
                        skillBlock
                        descriptionBlock
                        numbers
                        meta
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, SR.Space.s16)
                } else {
                    HStack(alignment: .top, spacing: SR.Space.s12) {
                        // Huy chương emoji thay số hạng, canh giữa theo dòng tên.
                        RankMedal(rank: position)
                            .frame(height: nameLine)

                        // Cột điểm chỉ bám dòng tên và dòng repo; dòng meta trải hết chiều ngang tới mũi tên,
                        // để đủ chỗ cho "skills.sh · GitHub" như Figma.
                        VStack(alignment: .leading, spacing: SR.Space.s4) {
                            HStack(alignment: .top, spacing: SR.Space.s12) {
                                skillBlock
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .layoutPriority(1)
                                numbers
                            }
                            descriptionBlock
                            meta
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        // Icon arrow-right-01 của Teera, cỡ 16, nét 1.5.
                        SRIcon(name: "teera-arrow-right-01", size: 16)
                            .foregroundStyle(Color.sr.iconSecondary)
                            .frame(width: SR.Size.disclosure, height: nameLine)
                            .accessibilityHidden(true)
                    }
                    .padding(.vertical, SR.Space.s16)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            // Read-only welcome rows expose their individual labels; Today buttons
            // retain the combined row label. Separators are not part of either.
            .accessibilityElement(children: showsChange ? .combine : .contain)
            if showsDivider {
                Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
                    .accessibilityHidden(true)
            }
        }
    }

    private var descriptionLine: String? {
        guard let text = skill.description?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }

    private var skillBlock: some View {
        VStack(alignment: .leading, spacing: SR.Space.s4) {
            // Nhãn "Not safety-checked" đứng ngay sau tên; tên dài thì xuống dòng dưới tên.
            if usesStackedLayout || !showsChange {
                name
                safetyBadge
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SR.Space.s8) { name.fixedSize(horizontal: true, vertical: false); safetyBadge }
                    VStack(alignment: .leading, spacing: SR.Space.s4) { name; safetyBadge }
                }
            }
            // Như skills.sh: dòng dưới tên là kho chủ/tên kho (anthropics/skills).
            if let repoLine {
                Text(repoLine)
                    .srFont(.monoBodyLoose)
                    .foregroundStyle(Color.sr.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The gain caption must not squeeze the description into an unreadable
    /// two-line column. Let it use the full text area below both columns and
    /// expand when actual content or Dynamic Type needs more than two lines.
    @ViewBuilder
    private var descriptionBlock: some View {
        if let descriptionLine {
            Text(descriptionLine)
                .srFont(.bodyMD)
                .foregroundStyle(Color.sr.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var name: some View {
        Text(skill.name)
            .srFont(.titleLG)
            .foregroundStyle(Color.sr.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: nameLine)
    }

    @ViewBuilder
    private var safetyBadge: some View {
        if skill.isUnchecked {
            if let badgeTip {
                SRBadge(label: L10n.t("Not safety-checked"), tone: .warning).fixedSize(horizontal: false, vertical: true)
                    .firstVisitTip(isPresented: badgeTip, onDismiss: onBadgeTipDismiss) {
                        FirstVisitTip(title: L10n.t("Not safety-checked"),
                                      message: L10n.choose("SkillRank has no current result showing all required checks passed. Review a skill before installing it.", "SkillRank chưa có kết quả hiện tại cho thấy tất cả kiểm tra bắt buộc đã đạt. Xem kỹ skill trước khi cài đặt."),
                                      step: L10n.t("2 OF 2"), action: L10n.t("Got it"), onAction: onBadgeTip)
                    }
            } else {
                SRBadge(label: L10n.t("Not safety-checked"), tone: .warning).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var repoLine: String? {
        if let repo = skill.repo, !repo.isEmpty { return repo }
        return skill.publisher.map { L10n.choose("by \($0)", "bởi \($0)") }
    }

    /// Dòng cuối như Figma 24/12: chấm màu + ngành · logo (chỉ GitHub, Awesome list) · tên nguồn đầy đủ, cách 4.
    @ViewBuilder
    private var meta: some View {
        // Nguồn có logo đứng trước để logo nằm sát tên của nó ("GitHub · skills.sh").
        let picked = Array(SourceInfo.ordered(skill.sources).prefix(2))
        let shown = picked.filter { SourceInfo.logo[$0] != nil } + picked.filter { SourceInfo.logo[$0] == nil }
        let names = shown.compactMap { SourceInfo.displayName[$0] }
        let logos = shown.compactMap { SourceInfo.logo[$0] }
        let field = skill.fields.first.flatMap(SkillField.init(rawValue:))
        if !names.isEmpty || field != nil {
            if !showsChange {
                let layout = usesStackedLayout
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: SR.Space.s4))
                    : AnyLayout(HStackLayout(alignment: .center, spacing: SR.Space.s4))
                layout {
                    if let field { fieldLabel(field) }
                    if !names.isEmpty {
                        HStack(spacing: SR.Space.s4) {
                            if !usesStackedLayout && field != nil { Text("·") }
                            ForEach(logos, id: \.self) { SourceLogo(asset: $0) }
                            Text(names.joined(separator: " · "))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .srFont(.bodySM)
                .foregroundStyle(Color.sr.textSecondary)
            } else {
              ViewThatFits(in: .horizontal) {
                if !usesStackedLayout {
                    HStack(spacing: SR.Space.s4) {
                        if let field {
                            fieldLabel(field)
                            if !names.isEmpty { Text("·") }
                        }
                        ForEach(logos, id: \.self) { SourceLogo(asset: $0) }
                        if !names.isEmpty { Text(names.joined(separator: " · ")) }
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
                VStack(alignment: .leading, spacing: SR.Space.s4) {
                    if let field { fieldLabel(field) }
                    ForEach(shown, id: \.self) { source in
                        if let label = SourceInfo.displayName[source] {
                            HStack(alignment: .center, spacing: SR.Space.s6) {
                                if let asset = SourceInfo.logo[source] { SourceLogo(asset: asset) }
                                Text(label).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
              .srFont(.bodySM)
              .foregroundStyle(Color.sr.textSecondary)
            }
        }
    }

    private func fieldLabel(_ field: SkillField) -> some View {
        HStack(spacing: SR.Space.s6) {
            Circle().fill(field.color).frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(L10n.t(field.rawValue))
                .srSemanticFont(.bodySMMedium)
                .foregroundStyle(Color.sr.textPrimary)
        }
    }

    /// Cột phải (Figma 30/12): lượt cài mới trong ngày lấy đúng "gain" của bộ gom, chú thích nhỏ bên dưới.
    /// Bảng vẫn xếp theo điểm xu hướng; dòng thay đổi hạng không hiện trên Today nữa.
    /// Skill không có lượt cài riêng thì "gain" là số sao mới của kho, nên chú thích ghi sao.
    private var gainValue: String {
        guard skill.gainBasis != "none" else { return "—" }
        let n = Int(skill.gain)
        return n > 0 ? "+" + ScoreText.grouped(n) : ScoreText.grouped(n)
    }

    private var gainCaption: String {
        if skill.gainBasis == "none" { return L10n.choose("no data yet", "chưa có số") }
        return skill.installs == nil ? L10n.choose("stars today", "sao hôm nay") : L10n.choose("installs today", "lượt cài hôm nay")
    }

    private var gainSpoken: String {
        if skill.gainBasis == "none" { return L10n.choose("Installs today: no data yet", "Lượt cài hôm nay: chưa có số") }
        let n = ScoreText.grouped(Int(skill.gain))
        return skill.installs == nil ? L10n.choose("\(n) new stars today", "\(n) sao mới hôm nay") : L10n.choose("\(n) new installs today", "\(n) lượt cài mới hôm nay")
    }

    private var numbers: some View {
        VStack(alignment: usesStackedLayout ? .leading : .trailing, spacing: SR.Space.s4) {
            Group {
                if skill.gainBasis == "none" {
                    // Same em dash, palette and titleMD sizing as the design.
                    // Native UILabel exposes its real text and opaque card
                    // surface; the thin glyph alone was flagged by the audit.
                    SRViewportText(text: gainValue, role: .gainUnavailable,
                                   foreground: Color.sr.textPrimary, surface: Color.sr.bgRaised)
                } else {
                    Text(gainValue)
                        .srFont(.titleMD)
                        .monospacedDigit()
                        .foregroundStyle(Color.sr.textPrimary)
                }
            }
                .frame(minHeight: usesStackedLayout ? nil : nameLine)
                .modifier(OptionalTip(isPresented: scoreTip, onDismiss: onScoreTipDismiss) {
                    FirstVisitTip(title: L10n.choose("Installs today", "Lượt cài hôm nay"),
                                  message: L10n.choose("New installs since yesterday\u{2019}s board. The list is still ranked by hot score: tap the i next to \u{201C}Ranked by hot score\u{201D} to see how it adds up.", "Lượt cài mới so với bảng hôm qua. Danh sách vẫn xếp theo điểm xu hướng: chạm biểu tượng i cạnh Xếp theo điểm xu hướng để xem cách tính."),
                                  step: L10n.t("1 OF 2"), action: L10n.t("Next"), onAction: onScoreTip)
                })
            Text(gainCaption)
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textSecondary)
        }
        .multilineTextAlignment(usesStackedLayout ? .leading : .trailing)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(gainSpoken)
        .fixedSize(horizontal: !usesStackedLayout, vertical: true)
    }

    @ViewBuilder
    private var change: some View {
        if firstDay || !showsChange {
            // Dòng trên đầu màn đã ghi "First board today", nên ở đây không nhắc lại.
            EmptyView()
        } else if skill.isNew || skill.rankChange == nil {
            Text(L10n.t("New"))
                .srFont(.bodySMMedium)
                .foregroundStyle(Color.sr.accentEmberText)
                .accessibilityLabel(L10n.t("New on the board today"))
        } else if let delta = skill.rankChange, delta > 0 {
            Text("▲ \(delta)")
                .srFont(.bodySMMedium)
                .foregroundStyle(Color.sr.statusSuccessText)
                .accessibilityLabel(L10n.choose("Up \(delta) places", "Tăng \(delta) hạng"))
        } else if let delta = skill.rankChange, delta < 0 {
            Text("▼ \(-delta)")
                .srFont(.bodySMMedium)
                .foregroundStyle(Color.sr.statusDangerText)
                .accessibilityLabel(L10n.choose("Down \(-delta) places", "Giảm \(-delta) hạng"))
        } else {
            Text("—")
                .srFont(.bodySMMedium)
                .foregroundStyle(Color.sr.textTertiary)
                .accessibilityLabel(L10n.t("Same place as yesterday"))
        }
    }

    /// 1284583 → 1.3M, 527812 → 527.8K. Chỉ làm tròn để hiện, số gốc giữ nguyên.
    static func compact(_ n: Int) -> String {
        let d = Double(n)
        if d >= 1_000_000 { return String(format: "%.1fM", d / 1_000_000) }
        if d >= 1_000 { return String(format: "%.1fK", d / 1_000) }
        return "\(n)"
    }
}

/// Nhãn cột "HOT SCORE" ở đầu thẻ bảng, canh với cột số (chừa mũi tên 16 + khoảng 12).
struct BoardColumnLabel: View {
    var body: some View {
        Text(L10n.t("HOT SCORE"))
            .srFont(.monoLabel)
            .foregroundStyle(Color.sr.textTertiary)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, SR.Size.disclosure + SR.Space.s12)
            .padding(.top, SR.Space.s12)
            .accessibilityHidden(true)
    }
}

/// Compact loading-board placeholder, matching the seven separated rows in Figma 197:14734.
struct BoardLoadingRow: View {
    let showsDivider: Bool
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: SR.Space.s12) {
                RoundedRectangle(cornerRadius: 4).fill(Color.sr.bgMuted).frame(width: 22, height: 14)
                RoundedRectangle(cornerRadius: 4).fill(Color.sr.bgMuted).frame(height: 14)
                RoundedRectangle(cornerRadius: 4).fill(Color.sr.bgMuted).frame(width: 52, height: 14)
            }
            .padding(.vertical, SR.Space.s16)
            if showsDivider { Rectangle().fill(Color.sr.borderSubtle).frame(height: 1) }
        }
        .accessibilityHidden(true)
    }
}

/// Dòng giữ chỗ khi đang tải.
struct SkillRowPlaceholder: View {
    var body: some View {
        HStack(alignment: .top, spacing: SR.Space.s12) {
            RoundedRectangle(cornerRadius: 4).fill(Color.sr.bgMuted).frame(width: 20, height: 14)
            VStack(alignment: .leading, spacing: SR.Space.s8) {
                RoundedRectangle(cornerRadius: 4).fill(Color.sr.bgMuted).frame(width: 140, height: 14)
                RoundedRectangle(cornerRadius: 4).fill(Color.sr.bgMuted).frame(height: 14)
                RoundedRectangle(cornerRadius: 4).fill(Color.sr.bgMuted).frame(width: 180, height: 14)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RoundedRectangle(cornerRadius: 4).fill(Color.sr.bgMuted).frame(width: 44, height: 18)
        }
        .padding(.vertical, SR.Space.s16)
        .accessibilityHidden(true)
    }
}

/// Chỉ gắn thẻ gợi ý khi có binding (dòng đầu tiên), để các dòng khác không mang popover.
private struct OptionalTip: ViewModifier {
    let isPresented: Binding<Bool>?
    let onDismiss: () -> Void
    let tip: () -> FirstVisitTip

    func body(content: Content) -> some View {
        if let isPresented {
            content.firstVisitTip(isPresented: isPresented, onDismiss: onDismiss, content: tip)
        } else {
            content
        }
    }
}
