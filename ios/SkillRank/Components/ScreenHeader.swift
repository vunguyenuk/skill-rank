import SwiftUI

/// Đầu màn: dòng ngày (Mono/Label), tiêu đề (Heading/H2), dòng tóm tắt (Body/MD), cách nhau 8.
/// Nút tùy chọn bên phải hàng tiêu đề (nút Settings của màn Today), vùng bấm 44.
struct ScreenHeader: View {
    var date: String?
    let title: String
    var summary: String?
    var trailingIcon: String?
    var trailingLabel: String = ""
    var trailingAction: (() -> Void)?
    /// Bấm dòng tóm tắt (Today: mở màn giải thích điểm nóng).
    var summaryAction: (() -> Void)?
    var summaryHint: String = ""
    var usesSemanticFont = false

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s8) {
            if let date {
                Text(date)
                    .srFont(.monoLabel)
                    .foregroundStyle(Color.sr.textTertiary)
            }
            HStack(alignment: .center) {
                Text(title)
                    .srFont(.headingH2, semantic: usesSemanticFont)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(Color.sr.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: SR.Space.s8)
                if let trailingIcon, let trailingAction {
                    Button(action: trailingAction) {
                        SRIcon(name: trailingIcon, size: 24)
                            .foregroundStyle(Color.sr.iconSecondary)
                            .frame(width: SR.Size.controlLg, height: SR.Size.controlLg)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                    .padding(.trailing, -10)
                    .accessibilityLabel(trailingLabel)
                }
            }
            if let summary {
                if let summaryAction {
                    Button(action: summaryAction) {
                        HStack(spacing: SR.Space.s6) {
                            Text(summary)
                                .srFont(.bodyMD)
                                .foregroundStyle(Color.sr.textSecondary)
                                .multilineTextAlignment(.leading)
                            // Icon information-circle của Teera, cho biết bấm được để xem giải thích.
                            SRIcon(name: "teera-information-circle", size: 16)
                                .foregroundStyle(Color.sr.iconSecondary)
                                .accessibilityHidden(true)
                        }
                        .frame(minHeight: SR.Size.controlLg, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                    .padding(.vertical, -12)
                    .accessibilityHint(summaryHint)
                } else if usesSemanticFont {
                    SRViewportText(text: summary, role: .summary,
                                   foreground: Color.sr.textSecondary, surface: Color.sr.bgCanvas,
                                   identifier: "compare-summary")
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text(summary)
                        .srFont(.bodyMD, semantic: usesSemanticFont)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(Color.sr.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// "SkillRank/Back Button": mũi tên arrow-right-01 xoay 180°, chữ Body/LG màu ember, cao 44.
struct BackButton: View {
    let title: String
    var visibleTitle: String? = nil
    var usesSemanticFont = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: SR.Space.s4) {
                SRIcon(name: "teera-arrow-right-01", size: 24)
                    .rotationEffect(.degrees(180))
                Text(visibleTitle ?? title).srFont(.bodyLG, semantic: usesSemanticFont)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Color.sr.accentEmberText)
            .padding(.trailing, SR.Space.s8)
            .frame(minHeight: SR.Size.controlLg)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(L10n.choose("Back to \(title)", "Quay lại \(title)"))
    }
}
