import SwiftUI
import UIKit

/// Huy chương thay số hạng ở đầu dòng skill (ý của Vu, 29/12): dùng đúng huy chương emoji của Apple.
/// Hạng 1 🥇, hạng 2 🥈, hạng 3 🥉, từ hạng 4 là 🏅.
/// Cỡ chữ 30 cho phần huy chương nhìn thấy khoảng 20×30, khớp Figma (bản "Huy chương emoji Apple · 29/12").
/// Đĩa huy chương nằm thấp trong khung chữ emoji, nên nhích lên 4 điểm để tâm đĩa trùng dòng tên.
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

    // This is an illustration, not readable text. Draw the same Apple Color
    // Emoji glyph at its native size and give the image a meaningful rank label.
    private var medalImage: UIImage {
        let glyph = NSAttributedString(string: emoji, attributes: [.font: UIFont.systemFont(ofSize: 30)])
        let metrics = glyph.size()
        let size = CGSize(width: ceil(metrics.width), height: ceil(metrics.height))
        return UIGraphicsImageRenderer(size: size).image { _ in glyph.draw(at: .zero) }
    }

    var body: some View {
        Image(uiImage: medalImage)
            .fixedSize()
            .offset(y: -4)
            .frame(width: 28, height: 28)
            .accessibilityLabel(L10n.choose("Rank \(rank)", "Hạng \(rank)"))
    }
}
