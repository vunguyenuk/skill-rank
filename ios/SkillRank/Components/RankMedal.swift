import SwiftUI

/// Huy chương thay số hạng ở đầu dòng skill (ý của Vu, 29/12): dùng đúng huy chương emoji của Apple.
/// Hạng 1 🥇, hạng 2 🥈, hạng 3 🥉, từ hạng 4 là 🏅.
/// Cỡ cố định như một hình vẽ. VoiceOver đọc "Hạng N" thay cho tên emoji.
struct RankMedal: View {
    let rank: Int

    private var emoji: String {
        switch rank {
        case 1: return "🥇"
        case 2: return "🥈"
        case 3: return "🥉"
        default: return "🏅"
        }
    }

    var body: some View {
        Text(emoji)
            .font(.system(size: 22))
            .frame(width: 28, height: 28)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.choose("Rank \(rank)", "Hạng \(rank)"))
    }
}
