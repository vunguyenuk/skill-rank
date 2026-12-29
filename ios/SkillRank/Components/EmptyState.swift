import SwiftUI

/// Màn trống giữa màn hình: hình minh họa (hoặc ô icon khi chưa có hình), tiêu đề, lời nhắn, nút tùy chọn.
struct EmptyState: View {
    /// Tên hình minh họa trong Assets (bộ Illustration của Figma). Không có thì dùng ô icon.
    var illustration: String?
    var icon: String = "teera-information-circle"
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: SR.Space.s12) {
            if let illustration, UIImage(named: illustration) != nil {
                Image(illustration)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 160)
                    .padding(.bottom, SR.Space.s12)
                    .accessibilityHidden(true)
                    .accessibilityIgnoresInvertColors()
            } else {
                SRIcon(name: icon, size: 20)
                    .foregroundStyle(Color.sr.iconPrimary)
                    .frame(width: 40, height: 40)
                    .background(Color.sr.bgMuted, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.sr.borderDefault, lineWidth: 1))
                    .accessibilityHidden(true)
            }
            Text(title)
                .srFont(.titleMD)
                .foregroundStyle(Color.sr.textPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .srFont(.bodyMD)
                .foregroundStyle(Color.sr.textSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .srFont(.titleMD)
                        .foregroundStyle(Color.sr.textPrimary)
                        .padding(.horizontal, SR.Space.s16)
                        .frame(minHeight: SR.Size.controlLg)
                        .background(Color.sr.actionSecondaryBg, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.sr.borderDefault, lineWidth: 1))
                }
                .buttonStyle(PressableStyle())
                .padding(.top, SR.Space.s4)
            }
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
