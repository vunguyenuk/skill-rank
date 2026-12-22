import SwiftUI

/// Màn trống giữa màn hình: ô icon, tiêu đề, lời nhắn, nút tùy chọn.
struct EmptyState: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: SR.Space.s12) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Color.sr.iconPrimary)
                .frame(width: 40, height: 40)
                .background(Color.sr.bgMuted, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.sr.borderDefault, lineWidth: 1))
                .accessibilityHidden(true)
            Text(title)
                .srFont(.titleMD)
                .foregroundStyle(Color.sr.textPrimary)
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
                .buttonStyle(.plain)
                .padding(.top, SR.Space.s4)
            }
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
