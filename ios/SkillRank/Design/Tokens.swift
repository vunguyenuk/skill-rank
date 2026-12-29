import SwiftUI

// Khoảng cách, bo góc, kích thước theo bộ biến Teera (space/*, radius/*).
enum SR {
    enum Space {
        static let s2: CGFloat = 2
        static let s4: CGFloat = 4
        static let s6: CGFloat = 6
        static let s8: CGFloat = 8
        static let s12: CGFloat = 12
        static let s16: CGFloat = 16
        static let s20: CGFloat = 20
    }

    enum Radius {
        static let sm: CGFloat = 8
        static let lg: CGFloat = 12
        static let xl: CGFloat = 16
        static let sheet: CGFloat = 20
        static let full: CGFloat = 999
    }

    enum Size {
        /// Vùng bấm tối thiểu của iPhone.
        static let controlLg: CGFloat = 44
        /// Ô logo nguồn trong dòng skill.
        static let sourceLogo: CGFloat = 20
        /// Logo trong ô, theo tỉ lệ logo mô hình của Teera (14 trong 24).
        static let sourceLogoGlyph: CGFloat = 12
        static let disclosure: CGFloat = 16
        static let rankColumn: CGFloat = 28
    }

    enum Motion {
        static let toastDuration: Double = 2
        static let copyFeedbackDuration: Double = 6
        /// Thanh có nút Undo cần ở lâu hơn để kịp đọc và bấm; VoiceOver bật thì giữ tới khi đóng.
        static let undoToastDuration: Double = 6
    }
}

extension View {
    /// Thẻ của Teera: nền raised, viền subtle, bo 16, bóng raised.
    func srCard(radius: CGFloat = SR.Radius.xl) -> some View {
        self
            .background(Color.sr.bgRaised, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.sr.borderSubtle, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.06), radius: 3, x: 0, y: 1)
    }
}

/// Thẻ nổi của Compare v3: nền color/bg/hover, viền color/border/default, bo 20,
/// bóng Teera Elevation/Overlay (0/4 blur 8 đen 32%, 0/16 blur 40 đen 40%, viền sáng trong 0/1 trắng 6%).
/// Ở chế độ sáng bóng đen đó quá nặng trên nền trắng nên giảm độ đậm.
private struct SROverlayCard: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: SR.Radius.sheet, style: .continuous)
        let dark = scheme == .dark
        return content
            .background(shape.fill(Color.sr.bgHover.shadow(.inner(color: .white.opacity(0.06), radius: 0, x: 0, y: 1))))
            .overlay(shape.strokeBorder(Color.sr.borderDefault, lineWidth: 1))
            .shadow(color: .black.opacity(dark ? 0.32 : 0.06), radius: 4, x: 0, y: 4)
            .shadow(color: .black.opacity(dark ? 0.40 : 0.08), radius: 20, x: 0, y: 16)
    }
}

extension View {
    func srOverlayCard() -> some View { modifier(SROverlayCard()) }
}
