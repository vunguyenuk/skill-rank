import SwiftUI
import UIKit

/// Icon của Teera (Hugeicons Stroke Rounded), tô theo màu chữ hoặc màu truyền vào.
/// Ở cỡ 14, 16 và 24 dùng bản "-s14/-s16/-s24" vẽ sẵn để nét luôn dày 1.5 như Figma
/// (icon gốc vẽ cho cỡ 20; thu nhỏ thì nét mảnh đi, phóng to thì nét dày lên).
struct SRIcon: View {
    let name: String
    var size: CGFloat = 16

    private var assetName: String {
        let variant = "\(name)-s\(Int(size))"
        return UIImage(named: variant) != nil ? variant : name
    }

    var body: some View {
        Image(assetName)
            .resizable()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// "SkillRank/Section Title": tiêu đề 16 và dòng phụ 13, cách 4.
struct SectionTitle: View {
    let title: String
    var subtitle: String?

    var body: some View {
        // Figma 24/12: chỉ chữ, không còn ô icon.
        VStack(alignment: .leading, spacing: SR.Space.s4) {
            Text(title)
                .srFont(.titleMD)
                .foregroundStyle(Color.sr.textPrimary)
            if let subtitle {
                Text(subtitle)
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Khối nền subtle, viền subtle, bo 16, đệm 16 (Why it’s hot, Before you install).
/// glow: quầng sáng ember sau tiêu đề, như "Glow" (300×120, mờ 80, cao hơn khối 78) trong Figma.
struct DetailPanel<Content: View>: View {
    var glow = false
    var pixels = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s12) { content }
            .padding(SR.Space.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack(alignment: .top) {
                    Color.sr.bgSubtle
                    if glow {
                        Ellipse()
                            .fill(Color.sr.accentEmber.opacity(0.22))
                            .frame(width: 300, height: 120)
                            .blur(radius: 40)
                            .offset(y: -78)
                    }
                    if pixels && colorScheme == .dark && !dynamicTypeSize.isAccessibilitySize {
                        Image("SharePixelStrip")
                            .resizable().scaledToFit()
                            .frame(maxWidth: 146)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .accessibilityHidden(true)
                            .accessibilityIgnoresInvertColors()
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: SR.Radius.xl, style: .continuous))
                .accessibilityHidden(true)
            }
            .overlay(RoundedRectangle(cornerRadius: SR.Radius.xl, style: .continuous)
                .strokeBorder(Color.sr.borderSubtle, lineWidth: 1))
    }
}

/// "SkillRank/Stat": số 20 Medium trên, nhãn 13 dưới, cách 4.
struct StatCell: View {
    let icon: String
    let value: String
    let label: String
    var isEmpty = false

    var body: some View {
        // Leading icon and metric share one row; accessibility sizes can wrap
        // without shrinking the value or truncating the label.
        VStack(alignment: .leading, spacing: SR.Space.s4) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SR.Space.s6) {
                    statIcon
                    statValue.fixedSize(horizontal: true, vertical: false)
                }
                HStack(alignment: .firstTextBaseline, spacing: SR.Space.s6) {
                    statIcon
                    statValue.fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(label)
                .srFont(.bodySM)
                .foregroundStyle(Color.sr.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isEmpty ? L10n.choose("\(label): no number", "\(label): không có số liệu") : "\(label): \(value)")
    }

    private var statIcon: some View {
        Image(icon)
            .resizable()
            .frame(width: 20, height: 20)
            .foregroundStyle(Color.sr.iconSecondary)
            .accessibilityHidden(true)
    }

    private var statValue: some View {
        Text(value)
            .srFont(.statValue)
            .foregroundStyle(Color.sr.textPrimary)
            .monospacedDigit()
    }
}

/// "SkillRank/Stat Grid": 2 cột, cách 8 ngang và 12 dọc.
struct StatGrid: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let stats: [(icon: String, value: String, label: String, isEmpty: Bool)]

    var body: some View {
        let columns = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        Grid(alignment: .leading, horizontalSpacing: SR.Space.s8, verticalSpacing: SR.Space.s12) {
            ForEach(Array(stride(from: 0, to: stats.count, by: columns)), id: \.self) { i in
                GridRow {
                    StatCell(icon: stats[i].icon, value: stats[i].value, label: stats[i].label, isEmpty: stats[i].isEmpty)
                    if columns == 2 && i + 1 < stats.count {
                        StatCell(icon: stats[i + 1].icon, value: stats[i + 1].value, label: stats[i + 1].label, isEmpty: stats[i + 1].isEmpty)
                    } else if columns == 2 {
                        Color.clear.frame(height: 0)
                    }
                }
            }
        }
    }
}

/// Kiểm an toàn của skills.sh trong "Before you install": mỗi bên kiểm một dòng, tên bên trái, kết quả bên phải.
/// Chữ trên badge theo đúng trạng thái skills.sh trả: pass, warn (nên xem lại), fail.
struct SafetyChecks: View {
    let audit: SkillAudit
    /// Đường kẻ trên cùng chỉ cần khi có 4 con số ngay phía trên trong cùng thẻ.
    var showsDivider = true

    var body: some View {
        // Một đường kẻ ngăn 4 con số phía trên với mục này (Vu 24/12): cách đều 16 ở trên và dưới
        // (khoảng cách 12 của card + 4). Các dòng cách nhau 10, không kẻ.
        VStack(alignment: .leading, spacing: 0) {
            if showsDivider {
                Rectangle().fill(Color.sr.borderSubtle).frame(height: 1)
                    .padding(.top, SR.Space.s4)
            }
            VStack(alignment: .leading, spacing: 10) {
                Text(L10n.t("SAFETY CHECKS · SKILLS.SH"))
                    .srFont(.monoLabel)
                    .foregroundStyle(Color.sr.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                if audit.results.isEmpty {
                    Text(L10n.t("Not checked yet"))
                        .srFont(.bodySM)
                        .foregroundStyle(Color.sr.textSecondary)
                } else {
                    ForEach(Array(audit.results.enumerated()), id: \.offset) { _, r in
                        HStack(spacing: SR.Space.s12) {
                            Circle()
                                .fill(Self.statusColor(r.status, text: false))
                                .frame(width: 8, height: 8)
                                .accessibilityHidden(true)
                            Text(r.provider)
                                .srFont(.bodySM)
                                .foregroundStyle(Color.sr.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(Self.label(r.status))
                                .srFont(.bodySM)
                                .foregroundStyle(Self.statusColor(r.status, text: true))
                                .multilineTextAlignment(.trailing)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(minHeight: 22)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .padding(.top, SR.Space.s16)
        }
    }

    static func label(_ status: String) -> String {
        switch status.lowercased() {
        case "pass": return L10n.t("Pass")
        case "warn": return L10n.t("Warn")
        case "fail": return L10n.t("Fail")
        default: return status
        }
    }

    private static func statusColor(_ status: String, text: Bool) -> Color {
        switch status.lowercased() {
        case "pass": return text ? Color.sr.statusSuccessText : Color.sr.statusSuccessFg
        case "warn": return text ? Color.sr.statusWarningText : Color.sr.statusWarningFg
        case "fail": return text ? Color.sr.statusDangerText : Color.sr.statusDangerFg
        default: return text ? Color.sr.textSecondary : Color.sr.iconSecondary
        }
    }
}

/// "SkillRank/Prompt Block": tiêu đề mono 11 + nút Copy 48×44, câu lệnh mono 12. Nền muted (tách khỏi nền sheet), viền subtle, bo 12.
struct PromptBlock: View {
    let title: String
    let prompt: String
    var copied = false
    let onCopy: () -> Void

    /// "Install · Claude or Codex" -> "Install".
    static func shortName(_ title: String) -> String {
        title.components(separatedBy: " · ").first ?? title
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s8) {
            HStack(spacing: SR.Space.s8) {
                Text(title)
                    .srFont(.monoLabel)
                    .foregroundStyle(Color.sr.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(copied ? L10n.t("Copied") : L10n.t("Copy"), action: onCopy)
                    .srFont(.bodySMMedium)
                    .foregroundStyle(Color.sr.textPrimary)
                    .padding(.horizontal, SR.Space.s8)
                    .frame(minWidth: 48, minHeight: SR.Size.controlLg)
                    .contentShape(Rectangle())
                    .accessibilityLabel(L10n.choose("Copy \(title) prompt", "Sao chép prompt \(title)"))
                    // Hai nút Copy trên cùng trang: cho gọi tên theo phần đầu ("Copy Install", "Copy Remove").
                    .accessibilityInputLabels([L10n.choose("Copy \(Self.shortName(title))", "Sao chép \(Self.shortName(title))"), L10n.t("Copy")])
            }
            Text(prompt)
                .srFont(.monoBody)
                .foregroundStyle(Color.sr.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .padding(.horizontal, SR.Space.s12)
        .padding(.bottom, SR.Space.s12)
        .background(Color.sr.bgMuted, in: RoundedRectangle(cornerRadius: SR.Radius.lg, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: SR.Radius.lg, style: .continuous)
            .strokeBorder(Color.sr.borderSubtle, lineWidth: 1))
    }
}

/// A daily trend line. Missing observations are gaps, not zero scores.
struct DailyChart: View {
    /// 30 ô, ô cuối là hôm nay; nil là ngày không có số.
    let series: [Double?]
    let dates: [String]
    let subtitle: String
    /// Câu ghi chú dưới cột (ví dụ điểm trước 23/12 bị bỏ vì công thức cũ).
    var note: String?
    var title: String = L10n.t("Hot score per day")
    var emptyText: String = L10n.choose("No score history yet.", "Chưa có lịch sử điểm.")

    private var window: ScorePlotWindow { ScorePlotWindow(series) }

    var body: some View {
        VStack(alignment: .leading, spacing: SR.Space.s12) {
            VStack(alignment: .leading, spacing: SR.Space.s4) {
                Text(title)
                    .srFont(.labelMD)
                    .foregroundStyle(Color.sr.textPrimary)
                Text(subtitle)
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
            }
            if window.values.isEmpty {
                Text(emptyText)
                    .srFont(.bodySM)
                    .foregroundStyle(Color.sr.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 64)
            } else {
                trendLine
                axisLabels
                if window.values.contains(where: { $0 == nil }) {
                    Text(L10n.t("Gaps indicate days with no available score."))
                        .srFont(.captionRegular)
                        .foregroundStyle(Color.sr.textSecondary)
                }
            }
            if let note {
                Text(note)
                    .srFont(.captionRegular)
                    .foregroundStyle(Color.sr.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibleSummary)
    }

    private var accessibleSummary: String {
        let count = window.values.compactMap { $0 }.count
        let gap = window.values.contains { $0 == nil }
        if window.values.isEmpty { return "\(title). \(subtitle). \(emptyText)" + (note.map { " " + $0 } ?? "") }
        let base = L10n.choose("\(title). \(subtitle). \(count) of the displayed \(window.values.count) days have a number.", "\(title). \(subtitle). Có số trong \(count)/\(window.values.count) ngày hiển thị.")
        return base + (gap ? " " + L10n.t("Gaps indicate days with no available score.") : "") + (note.map { " " + $0 } ?? "")
    }

    private func dateLabel(_ date: String) -> String {
        guard let parsed = SRDate.boardDay(date) else { return date }
        return SRDate.shortDay(parsed)
    }

    private var axisLabels: some View {
        HStack {
            if let start = window.startIndex, dates.indices.contains(start), let last = dates.last {
                if window.values.count == 1 {
                    Spacer()
                    Text(dateLabel(last))
                    Spacer()
                } else {
                    Text(dateLabel(dates[start]))
                    Spacer()
                    Text(dateLabel(last))
                }
            }
        }
        .srFont(.captionRegular)
        .foregroundStyle(Color.sr.textTertiary)
    }

    private var trendLine: some View {
        let values = window.values
        let top = max(values.compactMap { $0 }.max() ?? 0, 0.0001)
        return GeometryReader { geometry in
            let width = max(0, geometry.size.width - 8)
            let height = max(0, geometry.size.height - 8)
            let step = width / CGFloat(max(1, values.count - 1))
            let point: (Int, Double) -> CGPoint = { index, value in
                CGPoint(x: values.count == 1 ? geometry.size.width / 2 : 4 + CGFloat(index) * step, y: 4 + height * (1 - CGFloat(max(0, value) / top)))
            }
            ZStack {
                Path { path in
                    var previous: CGPoint?
                    for (index, value) in values.enumerated() {
                        guard let value else { previous = nil; continue }
                        let next = point(index, value)
                        if let previous { path.move(to: previous); path.addLine(to: next) }
                        previous = next
                    }
                }
                .stroke(Color.sr.chartSeries1, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                    if let value {
                        Circle()
                            .fill(index == values.count - 1 ? Color.sr.accentEmber : Color.sr.chartSeries1)
                            .frame(width: 6, height: 6)
                            .position(point(index, value))
                    }
                }
            }
        }
        .frame(height: 64)
        .accessibilityHidden(true)
    }
}

/// Nút của Teera cỡ LG: cao 44, viên thuốc, đệm ngang 20, icon 16 cách chữ 8.
/// Primary nền sáng rộng hết, Secondary viền, Ghost chỉ có chữ.
struct SRButton: View {
    enum Style { case primary, secondary, ghost }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let title: String
    var icon: String?
    var style: Style = .primary
    var fullWidth: Bool?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: SR.Space.s8) {
                if let icon {
                    SRIcon(name: icon)
                        .id(icon)
                        .transition(reduceMotion ? .opacity : .srIconSwap)
                }
                Text(title).srFont(.labelMD).multilineTextAlignment(.center)
                    .padding(.vertical, SR.Space.s4)
            }
            .animation(reduceMotion ? nil : .srIconSwap, value: icon)
            .foregroundStyle(style == .primary ? Color.sr.actionPrimaryFg : Color.sr.textPrimary)
            .padding(.horizontal, SR.Space.s20)
            .frame(maxWidth: (fullWidth ?? (style != .secondary)) ? .infinity : nil, minHeight: SR.Size.controlLg)
            .background {
                switch style {
                case .primary: Capsule().fill(Color.sr.actionPrimaryBg)
                case .secondary: Capsule().fill(Color.sr.actionSecondaryBg)
                case .ghost: Color.clear
                }
            }
            .overlay {
                if style == .secondary {
                    Capsule().strokeBorder(Color.sr.actionSecondaryBorder, lineWidth: 1)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
    }
}

/// Bấm thì mờ đi một chút, như trạng thái Pressed của Teera.
/// better-ui: bấm thì thu nhỏ còn 0.96 (không dưới 0.95), spring ngắn ngắt được.
/// Lớp mờ 0.7 giữ làm dấu hiệu tĩnh (không chạy hoạt ảnh); bật Giảm chuyển động thì chỉ còn lớp mờ.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressableBody(configuration: configuration)
    }

    private struct PressableBody: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
                .animation(reduceMotion ? nil : .spring(duration: 0.2, bounce: 0), value: configuration.isPressed)
                .opacity(configuration.isPressed ? 0.7 : 1)
        }
    }
}

/// better-ui: đổi icon thì hiện dần (opacity 0→1), phóng từ 0.25 lên 1 và bớt nhoè (blur 4→0).
struct IconSwapModifier: ViewModifier {
    let hidden: Bool
    func body(content: Content) -> some View {
        content
            .opacity(hidden ? 0 : 1)
            .scaleEffect(hidden ? 0.25 : 1)
            .blur(radius: hidden ? 4 : 0)
    }
}

extension AnyTransition {
    static var srIconSwap: AnyTransition {
        .modifier(active: IconSwapModifier(hidden: true), identity: IconSwapModifier(hidden: false))
    }
}

extension Animation {
    /// Spring 0.3 giây, không nảy, dùng cho đổi icon.
    static let srIconSwap = Animation.spring(duration: 0.3, bounce: 0)
}

/// "Toast" trong Figma: rộng hết, cao 56, bo 12, nền đảo màu, chữ 14 và nút hành động 16 Medium.
struct SRToast: View {
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(spacing: 0) {
            Text(message)
                .srFont(.bodyMD)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .srFont(.titleMD)
                    .padding(.horizontal, SR.Space.s12)
                    .frame(minHeight: SR.Size.controlLg)
            }
        }
        .foregroundStyle(Color.sr.actionPrimaryFg)
        .padding(.leading, SR.Space.s16)
        .padding(.trailing, SR.Space.s4)
        .frame(minHeight: 56)
        .background(Color.sr.actionPrimaryBg, in: RoundedRectangle(cornerRadius: SR.Radius.lg, style: .continuous))
    }
}
