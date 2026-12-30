import SwiftUI
import UIKit

// Màu lấy đúng từ bộ biến Teera (color/*) trong file Figma, hai chế độ Dark và Light.
// Tên theo bảng ghép tên: color/<nhóm>/<tên> trên Figma thành Color.sr.<nhómTên>.

extension Color {
    static let sr = SRColors()
}

struct SRColors {
    // Nền
    let bgCanvas = Color(dark: 0x161616, light: 0xFFFFFF)
    let bgRaised = Color(dark: 0x1E1E1E, light: 0xFFFFFF)
    let bgSubtle = Color(dark: 0x1E1E1E, light: 0xF7F7F7)
    let bgMuted = Color(dark: 0x2A2A2A, light: 0xF2F2F2)
    let bgHover = Color(dark: 0x232323, light: 0xF2F2F2)  // Figma color/bg/hover (neutral/880 · neutral/100)

    // Chữ
    let textPrimary = Color(dark: 0xF9FBFF, light: 0x0A0A0A)
    let textSecondary = Color(dark: 0xCFCFCF, light: 0x565656)
    let textTertiary = Color(dark: 0xA0A0A0, light: 0x666666, highDark: 0xC4C4C4, highLight: 0x4D4D4D)  // neutral/500 trên nền tối để đủ tương phản 4.5:1

    // Icon
    let iconPrimary = Color(dark: 0xF9FBFF, light: 0x0A0A0A)
    let iconSecondary = Color(dark: 0xA0A0A0, light: 0x666666, highDark: 0xC4C4C4, highLight: 0x4D4D4D)

    // Viền
    let borderSubtle = Color(dark: 0x3D3D3D, light: 0xECECEC, highDark: 0x6E6E6E, highLight: 0x8F8F8F)  // Figma color/border/subtle, bản tối đổi thành #3D3D3D ngày 23/12
    let borderDefault = Color(dark: 0x323232, light: 0xE3E3E3, highDark: 0x6E6E6E, highLight: 0x8F8F8F)
    let borderStrong = Color(dark: 0x3A3A3A, light: 0xCFCFCF, highDark: 0x767676, highLight: 0x767676)

    // Nút phụ, ô lọc
    let actionSecondaryBg = Color(dark: 0x1E1E1E, light: 0xFFFFFF)
    let actionSecondaryBorder = Color(dark: 0x323232, light: 0xE3E3E3, highDark: 0x6E6E6E, highLight: 0x8F8F8F)
    let actionPrimaryBg = Color(dark: 0xF9FBFF, light: 0x0A0A0A)
    let actionPrimaryFg = Color(dark: 0x0A0A0A, light: 0xF9FBFF)

    // Biểu đồ
    let chartSeries1 = Color(dark: 0xF2F2F2, light: 0x0A0A0A)

    // Điểm nhấn
    let accentEmber = Color(dark: 0xFA681D, light: 0xFA681D, highLight: 0xB8430A)  // cam đậm khi Tăng tương phản: icon và ô tick đạt 3:1
    // This fill is for the checkbox, not the native tab; black tick ≥4.5:1, outline ≥3:1 in light.
    let fieldSelectionFill = Color(dark: 0xFA681D, light: 0xD95612)
    let accentEmberText = Color(dark: 0xFCA777, light: 0xB8430A)

    // Chấm màu lĩnh vực (color/space/* của Teera)
    let spaceViolet = Color(dark: 0xA78BFA, light: 0x7552BE)
    let spaceSky = Color(dark: 0x7DD3FC, light: 0x147A9E)
    let spaceAmber = Color(dark: 0xFBBF24, light: 0x996A00)
    let spaceMint = Color(dark: 0x6EE7B7, light: 0x137B53)
    let spaceRose = Color(dark: 0xF97373, light: 0xB8424A)
    let textInverse = Color(dark: 0x0A0A0A, light: 0xF9FBFF)
    let bgInverse = Color(dark: 0xF9FBFF, light: 0x0A0A0A)

    // Trạng thái
    let statusSuccessBg = Color(dark: 0x1F3A2D, light: 0xECFDF3)
    let statusSuccessBorder = Color(dark: 0x275137, light: 0xD1FADF)
    let statusSuccessFg = Color(dark: 0x22C55E, light: 0x16A34A)
    let statusSuccessText = Color(dark: 0xB1EBC5, light: 0x15803D)

    let statusWarningBg = Color(dark: 0x33290F, light: 0xFFFBEB)
    let statusWarningBorder = Color(dark: 0x4A3A17, light: 0xFEF3C7)
    let statusWarningFg = Color(dark: 0xFBBF24, light: 0xD97706)
    let statusWarningText = Color(dark: 0xFCD88A, light: 0xB45309)

    let statusDangerBg = Color(dark: 0x3D1D1D, light: 0xFEF2F2)
    let statusDangerBorder = Color(dark: 0x5A2626, light: 0xFEE2E2)
    let statusDangerFg = Color(dark: 0xF97373, light: 0xDC2626)
    let statusDangerText = Color(dark: 0xFCA5A5, light: 0xB91C1C)
}

extension Color {
    /// Màu đổi theo chế độ sáng tối của máy.
    /// highDark/highLight: màu khi người dùng bật Tăng tương phản (Cài đặt > Trợ năng). Không bật thì giữ đúng màu Teera.
    init(dark: UInt32, light: UInt32, highDark: UInt32? = nil, highLight: UInt32? = nil) {
        self.init(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            if traits.accessibilityContrast == .high, let high = isDark ? highDark : highLight {
                return UIColor(hex: high)
            }
            return UIColor(hex: isDark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
