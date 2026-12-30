import SwiftUI

/// Logo nguồn trong ô tròn 20, nền muted, viền default, như "Model logo" của Teera.
/// GitHub: logo gốc (Simple Icons, CC0), không đổi hình, chỉ trắng trên nền tối hoặc đen trên nền sáng.
/// Awesome list: logo gốc. Các nguồn khác không có logo, chỉ ghi tên.
struct SourceLogo: View {
    let asset: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Image(asset)
            .resizable()
            .renderingMode(asset == "Logo-GitHub" ? .template : .original)
            .scaledToFit()
            .foregroundStyle(scheme == .dark ? Color.white : Color.black)
            .frame(width: SR.Size.sourceLogoGlyph, height: SR.Size.sourceLogoGlyph)
            // Logo màu gốc (Awesome list) giữ màu khi bật Đảo màu; logo GitHub đổi màu theo nền nên để iPhone đảo.
            .accessibilityIgnoresInvertColors(asset != "Logo-GitHub")
            .frame(width: SR.Size.sourceLogo, height: SR.Size.sourceLogo)
            .background(Color.sr.bgMuted, in: Circle())
            .overlay(Circle().strokeBorder(Color.sr.borderDefault, lineWidth: 1))
            .accessibilityHidden(true)
    }
}
