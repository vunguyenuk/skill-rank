import SwiftUI

/// Dòng skill trên bảng, theo component "Skill row" trong Figma:
/// hạng (28) · khối skill · cột số · mũi tên, cách nhau 12, đệm trên dưới 16.
struct SkillRow: View {
    let skill: BoardSkill
    /// Vị trí trong danh sách đang xem (01, 02…).
    let position: Int
    var isTop = false
    var showsDivider = true
    /// Bảng đầu tiên: chưa có hôm qua để so hạng.
    var firstDay = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: SR.Space.s12) {
                Text(String(format: "%02d", position))
                    .srFont(.monoBody)
                    .foregroundStyle(Color.sr.textSecondary)
                    .frame(width: SR.Size.rankColumn, alignment: .leading)
                    .frame(minHeight: isTop ? 32 : 24)

                skillBlock
                    .frame(maxWidth: .infinity, alignment: .leading)

                numbers

                // Icon arrow-right-01 của Teera, cỡ 16.
                Image("teera-arrow-right-01")
                    .resizable()
                    .frame(width: 16, height: 16)
                    .foregroundStyle(Color.sr.iconSecondary)
                    .frame(width: SR.Size.disclosure, height: isTop ? 32 : 24)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, SR.Space.s16)

            if showsDivider {
                Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var skillBlock: some View {
        VStack(alignment: .leading, spacing: SR.Space.s4) {
            Text(skill.name)
                .srFont(.titleMD)
                .foregroundStyle(Color.sr.textPrimary)
                .lineLimit(1)
            if let description = skill.description, !description.isEmpty {
                Text(description)
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            } else if let publisher = skill.publisher {
                Text("by \(publisher)")
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
                    .lineLimit(1)
            }
            sources
            if skill.isUnchecked {
                SRBadge(label: "Not safety-checked", tone: .warning)
                    .padding(.top, SR.Space.s4)
            }
        }
        .padding(.top, isTop ? 5 : SR.Space.s4)
    }

    /// Dòng cuối: ngành (chấm màu + tên), dấu ·, rồi logo và tên nguồn.
    @ViewBuilder
    private var sources: some View {
        let ordered = SourceInfo.ordered(skill.sources)
        let names = ordered.prefix(2).compactMap { SourceInfo.displayName[$0] }
        let field = skill.fields.first.flatMap(SkillField.init(rawValue:))
        if !names.isEmpty || field != nil {
            HStack(spacing: SR.Space.s4) {
                if let field {
                    HStack(spacing: SR.Space.s6) {
                        Circle().fill(field.color).frame(width: 8, height: 8)
                        Text(field.rawValue)
                            .srFont(.captionRegular)
                            .foregroundStyle(Color.sr.textSecondary)
                    }
                    .fixedSize()
                    if !names.isEmpty {
                        Text("·")
                            .srFont(.bodySM)
                            .foregroundStyle(Color.sr.textSecondary)
                            .accessibilityHidden(true)
                    }
                }
                if let logo = ordered.lazy.compactMap({ SourceInfo.logoAsset[$0] }).first {
                    SourceLogo(asset: logo)
                }
                if !names.isEmpty {
                    Text(names.joined(separator: " · "))
                        .srFont(.bodySM)
                        .foregroundStyle(Color.sr.textSecondary)
                        .lineLimit(1)
                }
            }
        }
    }

    /// Cột phải: điểm nóng (số bảng xếp theo, đúng giá trị trong latest.json) và mức đổi hạng.
    private var numbers: some View {
        VStack(alignment: .trailing, spacing: SR.Space.s4) {
            Text(ScoreText.number(skill.score, places: 3))
                .srFont(isTop ? .headingH3 : .titleMD)
                .foregroundStyle(Color.sr.textPrimary)
                .accessibilityLabel("Hot score \(ScoreText.number(skill.score, places: 3))")
            change
        }
        .fixedSize()
    }

    @ViewBuilder
    private var change: some View {
        if firstDay {
            // Dòng trên đầu màn đã ghi "First board today", nên ở đây không nhắc lại.
            EmptyView()
        } else if skill.isNew || skill.rankChange == nil {
            Text("New")
                .srFont(.bodySMMedium)
                .foregroundStyle(Color.sr.accentEmberText)
                .accessibilityLabel("New on the board today")
        } else if let delta = skill.rankChange, delta > 0 {
            Text("▲ \(delta)")
                .srFont(.bodySMMedium)
                .foregroundStyle(Color.sr.statusSuccessText)
                .accessibilityLabel("Up \(delta) places")
        } else if let delta = skill.rankChange, delta < 0 {
            Text("▼ \(-delta)")
                .srFont(.bodySMMedium)
                .foregroundStyle(Color.sr.statusDangerText)
                .accessibilityLabel("Down \(-delta) places")
        } else {
            Text("—")
                .srFont(.bodySMMedium)
                .foregroundStyle(Color.sr.textTertiary)
                .accessibilityLabel("Same place as yesterday")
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
        Text("HOT SCORE")
            .srFont(.monoLabel)
            .foregroundStyle(Color.sr.textTertiary)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, SR.Size.disclosure + SR.Space.s12)
            .padding(.top, SR.Space.s12)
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
