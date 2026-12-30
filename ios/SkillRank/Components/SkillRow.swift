import SwiftUI

/// Dòng skill trên bảng, theo component "Skill row" trong Figma:
/// khối skill · cột số · mũi tên, cách nhau 12, đệm trên dưới 16.
struct SkillRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openURL) private var openURL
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

    var body: some View {
        VStack(spacing: 0) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: SR.Space.s8) {
                    skillBlock
                    numbers
                    meta
                    skillFileTag
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, SR.Space.s16)
            } else {
            HStack(alignment: .top, spacing: SR.Space.s12) {
                // 30/12 Vu: bỏ huy chương, dòng bắt đầu bằng tên skill. Hạng vẫn đọc qua VoiceOver ở tên.
                // Cột điểm chỉ bám dòng tên và dòng repo; dòng meta trải hết chiều ngang tới mũi tên,
                // để đủ chỗ cho "skills.sh · GitHub" như Figma.
                VStack(alignment: .leading, spacing: SR.Space.s4) {
                    HStack(alignment: .top, spacing: SR.Space.s12) {
                        skillBlock
                            .frame(maxWidth: .infinity, alignment: .leading)
                        numbers
                    }
                    meta
                        .frame(maxWidth: .infinity, alignment: .leading)
                    skillFileTag
                }

                // Icon arrow-right-01 của Teera, cỡ 16, nét 1.5.
                SRIcon(name: "teera-arrow-right-01", size: 16)
                    .foregroundStyle(Color.sr.iconSecondary)
                    .frame(width: SR.Size.disclosure, height: nameLine)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, SR.Space.s16)
            }

            if showsDivider {
                Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var descriptionLine: String? {
        guard let text = skill.description?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }

    /// "↓ SKILL.md" (Figma 30/12, học theo uxo): viên viền mảnh mở đúng file SKILL.md của skill trên GitHub.
    /// Vẽ cao 28 nhưng vùng bấm 44. Dòng nằm trong nút mở chi tiết, nên dùng cử chỉ ưu tiên để chạm vào đây
    /// chỉ mở file. VoiceOver dùng thao tác "Open SKILL.md" gắn ở cả dòng (TodayView).
    @ViewBuilder
    private var skillFileTag: some View {
        if let url = skill.skillFileURL {
            Text("↓ SKILL.md")
                .srFont(.monoBody)
                .foregroundStyle(Color.sr.textSecondary)
                .padding(.vertical, 6)
                .padding(.horizontal, 12)
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.sr.borderSubtle, lineWidth: 1))
                .contentShape(Rectangle().inset(by: -8))
                .highPriorityGesture(TapGesture().onEnded { openURL(url) })
                .accessibilityHidden(true)
        }
    }

    private var skillBlock: some View {
        VStack(alignment: .leading, spacing: SR.Space.s4) {
            // Nhãn "Not safety-checked" đứng ngay sau tên; tên dài thì xuống dòng dưới tên.
            if dynamicTypeSize.isAccessibilitySize {
                name
                safetyBadge
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SR.Space.s8) { name; safetyBadge }
                    VStack(alignment: .leading, spacing: SR.Space.s4) { name; safetyBadge }
                }
            }
            // Như skills.sh: dòng dưới tên là kho chủ/tên kho (anthropics/skills).
            if let repoLine {
                Text(repoLine)
                    .srFont(.monoBodyLoose)
                    .foregroundStyle(Color.sr.textSecondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .truncationMode(.middle)
            }
            // Figma 30/12: một câu mô tả skill, tối đa 2 dòng, cắt đuôi. Không có mô tả thì ẩn hẳn.
            if let descriptionLine {
                Text(descriptionLine)
                    .srFont(.bodyMD)
                    .foregroundStyle(Color.sr.textSecondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    .truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var name: some View {
        Text(skill.name)
            .srFont(.titleLG)
            .foregroundStyle(Color.sr.textPrimary)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            .frame(minHeight: nameLine)
            .accessibilityLabel(L10n.choose("Rank \(position), \(skill.name)", "Hạng \(position), \(skill.name)"))
    }

    @ViewBuilder
    private var safetyBadge: some View {
        if skill.isUnchecked {
            if let badgeTip {
                SRBadge(label: L10n.t("Not safety-checked"), tone: .warning).fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
                    .firstVisitTip(isPresented: badgeTip, onDismiss: onBadgeTipDismiss) {
                        FirstVisitTip(title: L10n.t("Not safety-checked"),
                                      message: L10n.choose("SkillRank has no current result showing all required checks passed. Review a skill before installing it.", "SkillRank chưa có kết quả hiện tại cho thấy tất cả kiểm tra bắt buộc đã đạt. Xem kỹ skill trước khi cài đặt."),
                                      step: L10n.t("2 OF 2"), action: L10n.t("Got it"), onAction: onBadgeTip)
                    }
            } else {
                SRBadge(label: L10n.t("Not safety-checked"), tone: .warning).fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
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
            let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: SR.Space.s4)) : AnyLayout(HStackLayout(spacing: SR.Space.s4))
            layout {
                if let field {
                    HStack(spacing: SR.Space.s6) {
                        Circle().fill(field.color).frame(width: 8, height: 8)
                        Text(L10n.t(field.rawValue))
                    }
                    if !names.isEmpty && !dynamicTypeSize.isAccessibilitySize { Text("·") }
                }
                if dynamicTypeSize.isAccessibilitySize {
                    // Each source retains its own logo/label as a unit instead of
                    // leaving orphaned icons on a separate VoiceOver/text row.
                    ForEach(shown, id: \.self) { source in
                        if let label = SourceInfo.displayName[source] {
                            HStack(alignment: .center, spacing: SR.Space.s6) {
                                if let asset = SourceInfo.logo[source] { SourceLogo(asset: asset) }
                                Text(label).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                } else {
                    ForEach(logos, id: \.self) { SourceLogo(asset: $0) }
                    if !names.isEmpty { Text(names.joined(separator: " · ")) }
                }
            }
            .srFont(.bodySM)
            .foregroundStyle(Color.sr.textSecondary)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
        }
    }

    /// Cột phải: điểm nóng (số bảng xếp theo, đúng giá trị trong latest.json) và mức đổi hạng.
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
        VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: SR.Space.s4) {
            Text(gainValue)
                .srFont(.titleMD)
                .monospacedDigit()
                .foregroundStyle(Color.sr.textPrimary)
                .frame(height: dynamicTypeSize.isAccessibilitySize ? nil : nameLine)
                .modifier(OptionalTip(isPresented: scoreTip, onDismiss: onScoreTipDismiss) {
                    FirstVisitTip(title: L10n.choose("Installs today", "Lượt cài hôm nay"),
                                  message: L10n.choose("New installs since yesterday\u{2019}s board. The list is still ranked by hot score: tap the i next to \u{201C}Ranked by hot score\u{201D} to see how it adds up.", "Lượt cài mới so với bảng hôm qua. Danh sách vẫn xếp theo điểm xu hướng: chạm biểu tượng i cạnh Xếp theo điểm xu hướng để xem cách tính."),
                                  step: L10n.t("1 OF 2"), action: L10n.t("Next"), onAction: onScoreTip)
                })
            Text(gainCaption)
                .srFont(.captionRegular)
                .foregroundStyle(Color.sr.textSecondary)
        }
        .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(gainSpoken)
        .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: true)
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
