import SwiftUI

/// Ảnh chia sẻ một skill (Vu 25/12, "Làm cả 3"): tên, người đăng, điểm nóng, hạng và ngày của bảng,
/// dấu SkillRank, nền tối của Teera. Số lấy đúng từ latest.json. Không có nhãn nhỏ đặt trên tiêu đề.
struct ShareCard: View {
    let skill: BoardSkill
    let boardDate: String

    static let size = CGSize(width: 360, height: 450)

    private var dateText: String {
        let p = DateFormatter()
        p.calendar = Calendar(identifier: .gregorian)
        p.locale = Locale(identifier: "en_US_POSIX")
        p.timeZone = .gmt
        p.dateFormat = "yyyy-MM-dd"
        guard let d = p.date(from: boardDate) else { return boardDate }
        let o = DateFormatter()
        o.locale = Locale(identifier: "en_US")
        o.timeZone = .gmt
        o.dateFormat = "MMMM d, yyyy"
        return o.string(from: d)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image("ShareAppIcon")
                    .resizable()
                    .frame(width: 28, height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                Text("SkillRank")
                    .font(.custom("Geist-SemiBold", size: 17))
                    .foregroundStyle(Color(hex: 0xF9FBFF))
            }
            Spacer(minLength: 24)
            Text(skill.name)
                .font(.custom("Geist-SemiBold", size: 32))
                .tracking(-0.6)
                .foregroundStyle(Color(hex: 0xF9FBFF))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            if let repo = skill.repo {
                Text(repo)
                    .font(.custom("Geist-Regular", size: 15))
                    .foregroundStyle(Color(hex: 0xCFCFCF))
                    .lineLimit(1)
                    .padding(.top, 6)
            }
            Text(String(format: "%.3f", skill.score))
                .font(.custom("Geist-SemiBold", size: 72))
                .tracking(-2)
                .monospacedDigit()
                .foregroundStyle(Color(hex: 0xFCA777))
                .padding(.top, 28)
            Text(L10n.choose("Hot score · #\(skill.rank) on \(dateText)", "Điểm xu hướng · #\(skill.rank) ngày \(dateText)"))
                .font(.custom("Geist-Medium", size: 15))
                .foregroundStyle(Color(hex: 0xCFCFCF))
            Spacer(minLength: 24)
            Rectangle().fill(Color(hex: 0x3D3D3D)).frame(height: 1)
            Text("skill-rank-ecru.vercel.app")
                .font(.custom("Geist-Regular", size: 13))
                .foregroundStyle(Color(hex: 0x8C8C8C))
                .padding(.top, 12)
        }
        .padding(28)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .background(alignment: .topTrailing) {
            Image("SharePixelStrip")
                .resizable()
                .scaledToFit()
                .frame(width: 190)
        }
        .background(Color(hex: 0x161616))
    }

    /// Ảnh PNG 3x (1080 × 1350) để gửi qua bảng chia sẻ của iPhone.
    @MainActor
    static func image(skill: BoardSkill, boardDate: String) -> Image? {
        let renderer = ImageRenderer(content: ShareCard(skill: skill, boardDate: boardDate).environment(\.colorScheme, .dark))
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}

private extension Color {
    /// Ảnh chia sẻ luôn nền tối, nên dùng đúng mã màu tối của Teera, không đổi theo chế độ sáng.
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
