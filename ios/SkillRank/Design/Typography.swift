import SwiftUI
import CoreText
import UIKit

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
    case monoBodyLoose  // Geist Mono Regular 12/18 (dòng repo và số đếm trên nút lọc, 30/12)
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
        case .monoBody, .monoBodyLoose: return .system(.caption, design: .monospaced)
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
        case .monoBodyLoose: return ("GeistMono-Regular", 12, 18, 0, .caption)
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

/// A real UIKit label for long, independently readable headings and prose
/// in bounded scroll viewports. UILabel owns its actual native accessibility
/// element and geometry; no synthetic frames, masking, visibility conditions,
/// audit flags, or replacement accessibility labels are used.
struct SRViewportText: UIViewRepresentable {
    enum Role: Equatable {
        case section, body, summary, bodyEmphasized, gainUnavailable

        private var style: UIFont.TextStyle {
            self == .summary ? .subheadline : .body
        }

        func font(for traits: UITraitCollection) -> UIFont {
            switch self {
            case .section:
                return UIFontMetrics(forTextStyle: .body).scaledFont(
                    for: .monospacedSystemFont(ofSize: 17, weight: .medium),
                    compatibleWith: traits
                )
            case .bodyEmphasized:
                return UIFontMetrics(forTextStyle: .body).scaledFont(
                    for: .systemFont(ofSize: 17, weight: .semibold),
                    compatibleWith: traits
                )
            case .gainUnavailable:
                let base = UIFont(name: SRFont.titleMD.spec.name, size: SRFont.titleMD.spec.size)
                    ?? .systemFont(ofSize: SRFont.titleMD.spec.size, weight: .medium)
                return UIFontMetrics(forTextStyle: .headline).scaledFont(for: base, compatibleWith: traits)
            case .body, .summary:
                return UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
            }
        }
    }

    let text: String
    let role: Role
    let foreground: Color
    let surface: Color
    var identifier: String? = nil
    var isHeader = false

    // Observe the actual system traits so the hosting layout is remeasured
    // when the user changes content size or appearance.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme

    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        label.textAlignment = .natural
        label.adjustsFontForContentSizeCategory = true
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.defaultHigh, for: .vertical)
        label.isAccessibilityElement = true
        configure(label)
        return label
    }

    func updateUIView(_ label: UILabel, context: Context) {
        // These environment reads also invalidate the representable when
        // SwiftUI reflows. UIFontMetrics reads the UIKit content-size trait.
        _ = dynamicTypeSize
        _ = colorScheme
        configure(label)
    }

    private func configure(_ label: UILabel) {
        label.text = text
        label.font = role.font(for: label.traitCollection)
        label.textColor = UIColor(foreground)
        // Use the actual Figma surface token rather than text over a
        // composited card shadow. Native contrast inspection sees this
        // same opaque background behind the real rendered glyphs.
        label.backgroundColor = UIColor(surface)
        label.accessibilityIdentifier = identifier
        label.accessibilityTraits = isHeader ? [.staticText, .header] : .staticText
        label.invalidateIntrinsicContentSize()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UILabel, context: Context) -> CGSize? {
        if let proposedWidth = proposal.width, proposedWidth <= 0 { return .zero }
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
            ?? CGFloat.greatestFiniteMagnitude
        let measured = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: min(width, ceil(measured.width)), height: ceil(measured.height))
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
