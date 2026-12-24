import SwiftUI

/// Logo nguồn trong ô tròn 20, nền muted, viền default, như "Model logo" của Teera.
/// Đường nét logo lấy từ bộ Simple Icons (CC0), không tự vẽ.
struct SourceLogo: View {
    let asset: String
    /// Logo một màu, tô theo icon/primary.
    static let templates: Set<String> = ["Logo-GitHub", "Logo-SkillsSh"]

    var body: some View {
        Image(asset)
            .resizable()
            .renderingMode(SourceLogo.templates.contains(asset) ? .template : .original)
            .scaledToFit()
            .foregroundStyle(Color.sr.iconPrimary)
            .frame(width: SR.Size.sourceLogoGlyph, height: SR.Size.sourceLogoGlyph)
            .frame(width: SR.Size.sourceLogo, height: SR.Size.sourceLogo)
            .background(Color.sr.bgMuted, in: Circle())
            .overlay(Circle().strokeBorder(Color.sr.borderDefault, lineWidth: 1))
            .accessibilityHidden(true)
    }
}
