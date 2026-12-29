import SwiftUI

/// "SkillRank/Medal" (Figma 433:1460, 29/12, ý của Vu): thay số hạng ở đầu dòng skill.
/// 20×28: dải ruy băng hai thanh 5×11 (xanh nghiêng −20°, đỏ nghiêng +20°) trên một đĩa 18 có viền trong 1.
/// Hạng 1 vàng, 2 bạc, 3 đồng có số; từ hạng 4 là huy chương vàng có ngôi sao kem.
/// Huy chương chỉ để nhìn: VoiceOver đọc "Hạng N". Cỡ cố định như một hình vẽ, không giãn theo cỡ chữ.
struct RankMedal: View {
    let rank: Int

    private struct Metal {
        let top: UInt32
        let bottom: UInt32
        let rim: UInt32
        let ink: UInt32
    }

    private var metal: Metal {
        switch rank {
        case 2: return Metal(top: 0xE9ECF0, bottom: 0xA9B0BA, rim: 0x868D97, ink: 0x2B3036)
        case 3: return Metal(top: 0xE8A36A, bottom: 0xB0622D, rim: 0x8A4A1F, ink: 0xFFF4EA)
        default: return Metal(top: 0xFBD96A, bottom: 0xE2A317, rim: 0xB97F0A, ink: 0x5A3A00)
        }
    }

    var body: some View {
        let m = metal
        ZStack(alignment: .top) {
            // Ruy băng nằm sau đĩa.
            Rectangle().fill(medalColor(0x3E63DD))
                .frame(width: 5, height: 11)
                .rotationEffect(.degrees(-20))
                .offset(x: -3, y: 2)
            Rectangle().fill(medalColor(0xE5484D))
                .frame(width: 5, height: 11)
                .rotationEffect(.degrees(20))
                .offset(x: 3, y: 0)
            ZStack {
                Circle().fill(LinearGradient(colors: [medalColor(m.top), medalColor(m.bottom)],
                                             startPoint: .top, endPoint: .bottom))
                Circle().strokeBorder(medalColor(m.rim), lineWidth: 1)
                if rank <= 3 {
                    Text("\(rank)")
                        .font(.custom("Geist-SemiBold", fixedSize: 10))
                        .foregroundStyle(medalColor(m.ink))
                        .monospacedDigit()
                } else {
                    MedalStar()
                        .fill(medalColor(0xFFF3C4))
                        .overlay(MedalStar().stroke(medalColor(m.rim), lineWidth: 0.75))
                        .frame(width: 8, height: 8)
                }
            }
            .frame(width: 18, height: 18)
            .offset(y: 10)
        }
        .frame(width: 20, height: 28, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.choose("Rank \(rank)", "Hạng \(rank)"))
    }
}

/// Ngôi sao năm cánh nhỏ trên huy chương từ hạng 4.
private struct MedalStar: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * 0.45
        var p = Path()
        for i in 0..<10 {
            let r = i.isMultiple(of: 2) ? outer : inner
            let a = Double(i) * .pi / 5 - .pi / 2
            let pt = CGPoint(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

private func medalColor(_ hex: UInt32) -> Color {
    Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
}
