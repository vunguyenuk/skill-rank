import SwiftUI

/// Badge của Teera: viên thuốc cao 22, đệm ngang 8, chấm 6, cách 6, chữ Caption/Medium.
struct SRBadge: View {
    enum Tone { case neutral, success, warning, danger }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let label: String
    var tone: Tone = .neutral
    var showsDot = true

    var body: some View {
        HStack(spacing: SR.Space.s6) {
            if showsDot {
                Circle().fill(colors.dot).frame(width: 6, height: 6)
                    .accessibilityHidden(true)
            }
            Text(label)
                .srFont(.captionMedium)
                .foregroundStyle(colors.text)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
        }
        .padding(.horizontal, SR.Space.s8)
        .frame(minHeight: 22)
        .background(colors.bg, in: Capsule())
        .overlay(Capsule().strokeBorder(colors.border, lineWidth: 1))
    }

    private var colors: (bg: Color, border: Color, dot: Color, text: Color) {
        switch tone {
        case .neutral: return (Color.sr.bgMuted, Color.sr.borderDefault, Color.sr.iconSecondary, Color.sr.textSecondary)
        case .success: return (Color.sr.statusSuccessBg, Color.sr.statusSuccessBorder, Color.sr.statusSuccessFg, Color.sr.statusSuccessText)
        case .warning: return (Color.sr.statusWarningBg, Color.sr.statusWarningBorder, Color.sr.statusWarningFg, Color.sr.statusWarningText)
        case .danger: return (Color.sr.statusDangerBg, Color.sr.statusDangerBorder, Color.sr.statusDangerFg, Color.sr.statusDangerText)
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 12) {
        SRBadge(label: L10n.t("Top today"), tone: .success)
        SRBadge(label: L10n.t("Not safety-checked"), tone: .warning)
        SRBadge(label: L10n.t("Not enough data"), tone: .neutral, showsDot: false)
    }
    .padding()
    .background(Color.sr.bgCanvas)
}
