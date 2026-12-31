import SwiftUI

/// "Compare hint" trong tab Saved: hai skill cho lời khuyên giống nhau và nút "Compare them" (Figma 197:15031, 31/12).
struct CompareHint: View {
    let first: SavedSkill
    let second: SavedSkill
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s12) {
            Text(L10n.choose("\(first.name) and \(second.name) share keywords in their descriptions.", "\(first.name) và \(second.name) có từ khóa chung trong mô tả."))
                .srFont(.bodyMD)
                .foregroundStyle(Color.sr.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            SRButton(title: L10n.t("Compare them"), icon: "teera-git-compare", style: .secondary, action: action)
        }
        .padding(SR.Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Góc thẻ = góc nút (22) + khoảng cách tới mép (16), để góc trong và góc ngoài đồng tâm.
        .srCard(radius: 38)
    }
}
