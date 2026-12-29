import SwiftUI
import CoreText

// Kiểu chữ của Teera dùng trên màn Today, ghép với cỡ chữ động của iPhone (relativeTo)
// để chữ to nhỏ theo cài đặt Cỡ chữ trong máy.
enum SRFont: Equatable {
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
    case promptBody     // Geist Mono Regular 13/20, scales with body text
    case monoBody       // Geist Mono Regular 12/16
    case monoLabel      // Geist Mono Medium 11/14, +0.4

    // Use true semantic system fonts for compact headings and audited
    // comparison labels whose custom font sizes were not recognized at
    // all content categories. Prompt prose retains the bundled Geist Mono.
    var semantic: Font {
        switch self {
        case .numberHero, .headingH2: return .largeTitle.weight(.semibold)
        case .navTitle: return .headline.weight(.semibold)
        case .headingH3: return .title2.weight(.semibold)
        case .titleLG, .statValue: return .title3.weight(.medium)
        case .titleMD: return .headline.weight(.medium)
        case .bodyLG: return .body
        case .labelMD: return .subheadline.weight(.medium)
        case .captionRegular: return .caption
        case .bodyMD: return .subheadline
        case .bodySM: return .footnote
        case .bodySMMedium: return .footnote.weight(.medium)
        case .captionMedium: return .caption.weight(.medium)
        case .promptBody: return .system(.body, design: .monospaced)
        case .monoBody: return .system(.caption, design: .monospaced)
        case .monoLabel: return .system(.caption2, design: .monospaced).weight(.medium)
        }
    }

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
        case .promptBody: return ("GeistMono-Regular", 13, 20, 0, .body)
        case .monoBody: return ("GeistMono-Regular", 12, 16, 0, .caption)
        case .monoLabel: return ("GeistMono-Medium", 11, 14, 0.4, .body)
        }
    }
}

extension View {
    func srFont(_ style: SRFont, semantic: Bool = false) -> some View {
        let s = style.spec
        let font = (semantic || style == .monoLabel) ? style.semantic : Font.custom(s.name, size: s.size, relativeTo: s.relativeTo)
        return self
            .font(font)
            .tracking(s.tracking)
            .lineSpacing(max(0, s.lineHeight - s.size * 1.2))
    }

    // Section headings need the complete body Dynamic Type size range,
    // rather than compact caption2 sizes that repeat at several categories.
    // Keep the monospaced visual role and allow unlimited vertical lines.
    func srSectionLabel() -> some View {
        self
            .font(.system(.body, design: .monospaced).weight(.medium))
            .fixedSize(horizontal: false, vertical: true)
    }

    func srSemanticFont(_ style: SRFont) -> some View {
        self
            .font(style.semantic)
            .fixedSize(horizontal: false, vertical: true)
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
