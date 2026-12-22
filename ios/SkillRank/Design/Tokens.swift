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
    }
}

extension View {
    /// Thẻ của Teera: nền raised, viền subtle, bo 16, bóng raised.
    func srCard() -> some View {
        self
            .background(Color.sr.bgRaised, in: RoundedRectangle(cornerRadius: SR.Radius.xl, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: SR.Radius.xl, style: .continuous)
                    .strokeBorder(Color.sr.borderSubtle, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.06), radius: 3, x: 0, y: 1)
    }
}
