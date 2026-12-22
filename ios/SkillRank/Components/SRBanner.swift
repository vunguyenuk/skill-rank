import SwiftUI

/// Khung báo ngắn trên đầu danh sách (mất mạng, thiếu nguồn).
struct SRBanner: View {
    enum Tone { case neutral, warning }

    let message: String
    var tone: Tone = .neutral

    /// Cảnh báo dùng icon chấm alert-circle; mất mạng chưa có icon chấm nên giữ biểu tượng hệ thống.
    @ViewBuilder private var icon: some View {
        if tone == .warning {
            Image("icon-alert-circle-bold").resizable().frame(width: 16, height: 16)
        } else {
            Image(systemName: "wifi.slash").font(.system(size: 13, weight: .medium))
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: SR.Space.s8) {
            icon
                .foregroundStyle(tone == .warning ? Color.sr.statusWarningFg : Color.sr.iconSecondary)
                .frame(width: 16, height: 18)
                .accessibilityHidden(true)
            Text(message)
                .srFont(.bodySM)
                .foregroundStyle(tone == .warning ? Color.sr.statusWarningText : Color.sr.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(SR.Space.s12)
        .background(tone == .warning ? Color.sr.statusWarningBg : Color.sr.bgMuted,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(tone == .warning ? Color.sr.statusWarningBorder : Color.sr.borderDefault, lineWidth: 1)
        )
    }
}
