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
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return self
            .background {
                shape.fill(Color.sr.bgRaised)
                    .shadow(color: .black.opacity(0.06), radius: 3, x: 0, y: 1)
            }
            .overlay(shape.strokeBorder(Color.sr.borderSubtle, lineWidth: 1))
    }
}

/// Thẻ nổi của Compare v3: nền color/bg/hover, viền color/border/default, bo 20,
/// bóng Teera Elevation/Overlay (0/4 blur 8 đen 32%, 0/16 blur 40 đen 40%), chỉ trên nền thẻ.
/// Ở chế độ sáng bóng đen đó quá nặng trên nền trắng nên giảm độ đậm.
private struct SROverlayCard: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: SR.Radius.sheet, style: .continuous)
        let dark = scheme == .dark
        return content
            .background {
                // Elevation belongs to the card surface. A flat opaque interior
                // keeps large and small label contrast stable, independently of the shadow.
                shape.fill(Color.sr.bgHover)
                    .shadow(color: .black.opacity(dark ? 0.32 : 0.06), radius: 4, x: 0, y: 4)
                    .shadow(color: .black.opacity(dark ? 0.40 : 0.08), radius: 20, x: 0, y: 16)
            }
            .overlay(shape.strokeBorder(Color.sr.borderDefault, lineWidth: 1))
    }
}

extension View {
    func srOverlayCard() -> some View { modifier(SROverlayCard()) }
}

/// A pushed screen with a visible native tab needs a real scroll viewport,
/// not text that fades under the tab's glass. The TabView still owns the
/// bottom safe area. Reserve only a small 8-point clearance as a
/// non-scrolling sibling; all content remains reachable through ScrollView.
struct SRTabScrollViewport<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            scrollContent
            Color.sr.bgCanvas
                .frame(height: SR.Space.s8)
                .accessibilityHidden(true)
        }
        // Make the real bounded viewport an accessibility container, not an
        // ungrouped set of children with frames extending into the glass tab.
        // .contain preserves every child (including native scroll actions).
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var scrollContent: some View {
        if #available(iOS 26.0, *) {
            // Native iOS 26 scroll-edge blur is for overlapping controls.
            // This viewport intentionally ends before those controls.
            content.scrollEdgeEffectHidden(true, for: .bottom)
        } else {
            content
        }
    }
}
