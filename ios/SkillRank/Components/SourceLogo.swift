import SwiftUI

/// Logo nguồn trong ô tròn 20, nền muted, viền default, như "Model logo" của Teera.
/// Đường nét logo lấy từ bộ Simple Icons (CC0), không tự vẽ.
struct SourceLogo: View {
    let asset: String

    var body: some View {
        Image(asset)
            .resizable()
            .renderingMode(asset == "Logo-GitHub" ? .template : .original)
            .scaledToFit()
            .foregroundStyle(Color.sr.iconPrimary)
            .frame(width: SR.Size.sourceLogoGlyph, height: SR.Size.sourceLogoGlyph)
            .frame(width: SR.Size.sourceLogo, height: SR.Size.sourceLogo)
            .background(Color.sr.bgMuted, in: Circle())
            .overlay(Circle().strokeBorder(Color.sr.borderDefault, lineWidth: 1))
            .accessibilityHidden(true)
    }
}
