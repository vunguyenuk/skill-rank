import SwiftUI

/// Dấu nguồn trong ô tròn 20, nền muted, viền default, như "Model logo" của Teera.
/// GitHub: logo gốc (Simple Icons, CC0), không đổi hình, chỉ trắng trên nền tối hoặc đen trên nền sáng.
/// Awesome list: logo gốc. skills.sh, Hacker News, Stack Overflow: chữ viết tắt Geist SemiBold 9, màu text/primary.
struct SourceLogo: View {
    let mark: SourceInfo.Mark
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        glyph
            .frame(width: SR.Size.sourceLogo, height: SR.Size.sourceLogo)
            .background(Color.sr.bgMuted, in: Circle())
            .overlay(Circle().strokeBorder(Color.sr.borderDefault, lineWidth: 1))
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var glyph: some View {
        switch mark {
        case .monogram(let text):
            Text(text)
                .font(.custom("Geist-SemiBold", fixedSize: 9))
                .foregroundStyle(Color.sr.textPrimary)
                .lineLimit(1)
                .fixedSize()
        case .asset(let name):
            Image(name)
                .resizable()
                .renderingMode(name == "Logo-GitHub" ? .template : .original)
                .scaledToFit()
                .foregroundStyle(scheme == .dark ? Color.white : Color.black)
                .frame(width: SR.Size.sourceLogoGlyph, height: SR.Size.sourceLogoGlyph)
        }
    }
}
