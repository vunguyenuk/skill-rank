import SwiftUI

/// Đầu màn: dòng ngày (Mono/Label), tiêu đề (Heading/H2), dòng tóm tắt (Body/MD), cách nhau 8.
struct ScreenHeader: View {
    var date: String?
    let title: String
    var summary: String?

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s8) {
            if let date {
                Text(date)
                    .srFont(.monoLabel)
                    .foregroundStyle(Color.sr.textTertiary)
            }
            Text(title)
                .srFont(.headingH2)
                .foregroundStyle(Color.sr.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let summary {
                Text(summary)
                    .srFont(.bodyMD)
                    .foregroundStyle(Color.sr.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
