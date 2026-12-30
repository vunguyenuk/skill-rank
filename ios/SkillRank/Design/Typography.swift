import SwiftUI
import CoreText

// Kiểu chữ của Teera dùng trên màn Today, ghép với cỡ chữ động của iPhone (relativeTo)
// để chữ to nhỏ theo cài đặt Cỡ chữ trong máy.
enum SRFont {
    case numberHero     // Geist SemiBold 40/48, -1.2
    case headingH2      // Geist SemiBold 32/40, -0.6
    case navTitle       // Geist SemiBold 17/22 (tiêu đề nhỏ trên thanh khi cuộn)
    case headingH3      // Geist SemiBold 24/32, -0.2
    case titleLG        // Geist Medium 20/28, -0.2
    case titleMD        // Geist Medium 16/24, -0.2
    case bodyLG         // Geist Regular 16/24
    case statValue      // Geist Medium 20/28
    case labelMD        // Geist Medium 14/20
    case captionRegular // Geist Regular 12/16
    case bodyMD         // Geist Regular 14/20
    case bodySM         // Geist Regular 13/18
    case bodySMMedium   // Geist Medium 13/18
    case captionMedium  // Geist Medium 12/16
    case monoBody       // Geist Mono Regular 12/16
    case monoBodyLoose  // Geist Mono Regular 12/18 (dòng repo và số đếm trên nút lọc, 30/12)
    case monoLabel      // Geist Mono Medium 11/14, +0.4

    var spec: (name: String, size: CGFloat, lineHeight: CGFloat, tracking: CGFloat, relativeTo: Font.TextStyle) {
        switch self {
        case .numberHero: return ("Geist-SemiBold", 40, 48, -1.2, .largeTitle)
        case .headingH2: return ("Geist-SemiBold", 32, 40, -0.6, .largeTitle)
        case .navTitle: return ("Geist-SemiBold", 17, 22, 0, .headline)
        case .headingH3: return ("Geist-SemiBold", 24, 32, -0.2, .title2)
        case .titleLG: return ("Geist-Medium", 20, 28, -0.2, .title3)
        case .titleMD: return ("Geist-Medium", 16, 24, -0.2, .headline)
        case .bodyLG: return ("Geist-Regular", 16, 24, 0, .body)
        case .statValue: return ("Geist-Medium", 20, 28, 0, .title3)
        case .labelMD: return ("Geist-Medium", 14, 20, 0, .subheadline)
        case .captionRegular: return ("Geist-Regular", 12, 16, 0, .caption)
        case .bodyMD: return ("Geist-Regular", 14, 20, 0, .subheadline)
        case .bodySM: return ("Geist-Regular", 13, 18, 0, .footnote)
        case .bodySMMedium: return ("Geist-Medium", 13, 18, 0, .footnote)
        case .captionMedium: return ("Geist-Medium", 12, 16, 0, .caption)
        case .monoBody: return ("GeistMono-Regular", 12, 16, 0, .caption)
        case .monoBodyLoose: return ("GeistMono-Regular", 12, 18, 0, .caption)
        case .monoLabel: return ("GeistMono-Medium", 11, 14, 0.4, .caption2)
        }
    }
}

extension View {
    func srFont(_ style: SRFont) -> some View {
        let s = style.spec
        return self
            .font(.custom(s.name, size: s.size, relativeTo: s.relativeTo))
            .tracking(s.tracking)
            .lineSpacing(max(0, s.lineHeight - s.size * 1.2))
    }
}

/// Nạp 5 tệp chữ Geist đi kèm app (Resources/Fonts) khi app mở.
enum FontRegistrar {
    static func registerBundledFonts() {
        let names = ["Geist-Regular", "Geist-Medium", "Geist-SemiBold", "GeistMono-Regular", "GeistMono-Medium"]
        for name in names {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
