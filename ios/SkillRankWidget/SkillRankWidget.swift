import WidgetKit
import SwiftUI
import CoreText
import UIKit

// Widget màn hình chính: 3 skill nóng nhất của bảng hôm nay (tên và điểm nóng, đúng số trong latest.json).
// Widget tự tải latest.json công khai (không cần App Group, nên chưa cần tài khoản Apple Developer)
// và giữ bản gần nhất trong thư mục của widget để dùng khi mất mạng.
// Chạm một skill: mở app vào đúng trang chi tiết (skillrank://skill/<key>).

@main
struct SkillRankWidgetBundle: WidgetBundle {
    var body: some Widget {
        TopSkillsWidget()
        LockScreenTopWidget()
    }
}

struct TopSkillsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TopSkills", provider: TopSkillsProvider()) { entry in
            TopSkillsView(entry: entry)
                .padding(16)
                .containerBackground(for: .widget) {
                    // Nền canvas, viền 1pt border/subtle theo đúng hình widget của hệ thống (bo góc do iPhone quyết định).
                    ZStack {
                        WColor.canvas
                        ContainerRelativeShape().strokeBorder(WColor.border, lineWidth: 1)
                    }
                }
        }
        .contentMarginsDisabled()
        .configurationDisplayName(WL10n.choose("Hot skills today", "Skill xu hướng hôm nay"))
        .description(WL10n.choose("The top 3 skills on today’s SkillRank board.", "3 skill đứng đầu bảng SkillRank hôm nay."))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Dữ liệu

/// Chỉ các trường widget cần, đọc lỏng như app: thiếu trường thì bỏ qua.
struct WidgetBoard: Codable {
    let date: String
    let generatedAt: String?
    let skills: [Item]

    struct Item: Codable, Identifiable {
        let rank: Int?
        let key: String
        let name: String
        let repo: String?
        let score: Double?
        let audit: Audit?
        var id: String { key }
        var failed: Bool { audit?.results?.contains { $0.status?.lowercased() == "fail" } ?? false }
    }
    struct Audit: Codable { let results: [Result]? }
    struct Result: Codable { let status: String? }

    /// 3 skill đầu theo hạng, bỏ skill có bên kiểm ghi "fail" như Today.
    var top3: [Item] {
        Array(skills.filter { !$0.failed }.sorted { ($0.rank ?? .max) < ($1.rank ?? .max) }.prefix(3))
    }
}

struct TopSkillsEntry: TimelineEntry {
    let date: Date
    let board: WidgetBoard?
    var isPlaceholder = false

    /// Bảng mới thường ra lúc 7:00 giờ Việt Nam; quá 8:00 mà vẫn là bảng cũ thì ghi ngày của bảng.
    var isStale: Bool {
        guard let made = board?.generatedAt.flatMap(Self.parse) else { return false }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        guard let due = utc.date(byAdding: .minute, value: 25 * 60, to: utc.startOfDay(for: made)) else { return false }
        return date >= due
    }

    /// "DEC 24", hoặc "BOARD OF DEC 23" khi bảng chưa cập nhật.
    var headerDate: String? {
        guard let label = boardDateLabel?.uppercased(with: WL10n.locale) else { return nil }
        return isStale ? WL10n.choose("BOARD OF \(label)", "BẢNG NGÀY \(label)") : label
    }

    var boardDateLabel: String? {
        guard let raw = board?.date else { return nil }
        let p = DateFormatter()
        p.calendar = Calendar(identifier: .gregorian)
        p.locale = Locale(identifier: "en_US_POSIX")
        p.dateFormat = "yyyy-MM-dd"
        guard let d = p.date(from: raw) else { return raw }
        let o = DateFormatter()
        o.locale = WL10n.locale
        o.dateFormat = WL10n.isVietnamese ? "d MMM" : "MMM d"
        return o.string(from: d)
    }

    static func parse(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: s) ?? ISO8601DateFormatter().date(from: s)
    }
}

struct TopSkillsProvider: TimelineProvider {
    static let latestURL = URL(constant: "https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/latest.json")

    private var cacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("widget-latest.json")
    }

    func placeholder(in context: Context) -> TopSkillsEntry {
        TopSkillsEntry(date: .now, board: nil, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (TopSkillsEntry) -> Void) {
        if let cached = readCache() {
            completion(TopSkillsEntry(date: .now, board: cached))
        } else if context.isPreview {
            completion(placeholder(in: context))
        } else {
            Task { completion(TopSkillsEntry(date: .now, board: await load())) }
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TopSkillsEntry>) -> Void) {
        Task {
            let board = await load()
            let entry = TopSkillsEntry(date: .now, board: board)
            // Bảng hôm nay đã có: hỏi lại lúc 7:15 sáng mai (0:15 UTC). Chưa có hoặc lỗi: thử lại sau 1 giờ.
            let next: Date
            if let board, !entry.isStale, let made = board.generatedAt.flatMap(TopSkillsEntry.parse) {
                var utc = Calendar(identifier: .gregorian)
                utc.timeZone = .gmt
                next = utc.date(byAdding: .minute, value: 24 * 60 + 15, to: utc.startOfDay(for: made)) ?? .now.addingTimeInterval(3600)
            } else {
                next = .now.addingTimeInterval(3600)
            }
            completion(Timeline(entries: [entry], policy: .after(max(next, .now.addingTimeInterval(900)))))
        }
    }

    private func load() async -> WidgetBoard? {
        var request = URLRequest(url: Self.latestURL)
        request.timeoutInterval = 15
        if let (data, response) = try? await URLSession.shared.data(for: request),
           (response as? HTTPURLResponse)?.statusCode == 200,
           let board = try? JSONDecoder().decode(WidgetBoard.self, from: data) {
            let cached = readCache()
            let prior = cached.flatMap { BoardRevision(day: $0.date, generatedAt: $0.generatedAt ?? "") }
            guard BoardRevision.accepts(day: board.date, generatedAt: board.generatedAt ?? "", over: prior) else { return cached }
            try? data.write(to: cacheURL, options: .atomic)
            return board
        }
        return readCache()
    }

    private func readCache() -> WidgetBoard? {
        guard let data = try? Data(contentsOf: cacheURL) else { return nil }
        return try? JSONDecoder().decode(WidgetBoard.self, from: data)
    }
}

extension URL {
    /// Địa chỉ cố định viết sẵn trong code (bản riêng của widget, cùng cách với app).
    init(constant: StaticString) {
        guard let url = URL(string: "\(constant)") else { preconditionFailure("Invalid constant URL: \(constant)") }
        self = url
    }
}

// MARK: - Ngôn ngữ

/// Widget chưa đọc được lựa chọn ngôn ngữ trong app (cần App Group, tức cần tài khoản Apple Developer),
/// nên theo ngôn ngữ của máy, giống lựa chọn "Theo máy" mặc định của app.
enum WL10n {
    static var isVietnamese: Bool {
        for language in Locale.preferredLanguages {
            let base = language.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" }).first
            if base == "vi" { return true }
            if base == "en" { return false }
        }
        return false
    }
    static var locale: Locale { Locale(identifier: isVietnamese ? "vi_VN" : "en_US") }
    static func choose(_ english: String, _ vietnamese: String) -> String { isVietnamese ? vietnamese : english }
    static var openToLoad: String { choose("Open SkillRank to load today’s board.", "Mở SkillRank để tải bảng hôm nay.") }
}

// MARK: - Giao diện (màu và chữ của Teera, như app)

enum WColor {
    static let canvas = Color(dark: 0x161616, light: 0xFFFFFF)
    static let textPrimary = Color(dark: 0xF9FBFF, light: 0x0A0A0A)
    static let textSecondary = Color(dark: 0xCFCFCF, light: 0x565656)
    static let textTertiary = Color(dark: 0x8C8C8C, light: 0x767676)
    static let border = Color(dark: 0x3D3D3D, light: 0xECECEC)
    static let emberText = Color(dark: 0xFCA777, light: 0xB8430A)
}

extension Color {
    init(dark: UInt32, light: UInt32) {
        func rgb(_ v: UInt32) -> UIColor {
            UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                    blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        }
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? rgb(dark) : rgb(light) })
    }
}

enum WidgetFonts {
    static let registered: Bool = {
        for name in ["Geist-Regular", "Geist-Medium", "Geist-SemiBold", "GeistMono-Medium"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
        return true
    }()
}

/// Figma "Widget · Home Screen 24/12" (trang 01): nền canvas, viền 1pt, đệm 16, khối cách nhau 10.
struct TopSkillsView: View {
    let entry: TopSkillsEntry
    @Environment(\.widgetFamily) private var family

    init(entry: TopSkillsEntry) {
        _ = WidgetFonts.registered
        self.entry = entry
    }

    private var isSmall: Bool { family == .systemSmall }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if entry.isPlaceholder {
                content(top: nil, rest: [])
                    .redacted(reason: .placeholder)
            } else if let board = entry.board, let first = board.top3.first {
                content(top: first, rest: Array(board.top3.dropFirst()))
            } else {
                Text(WL10n.openToLoad)
                    .font(.custom("Geist-Regular", size: 14))
                    .foregroundStyle(WColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Dải pixel như card "Why it’s hot": góc trên phải, rộng 140 (bảng cũ 124), nằm dưới chữ. Bản nhỏ không có.
        .background(alignment: .topTrailing) {
            if !isSmall && !entry.isPlaceholder {
                Image("WidgetPixelStrip")
                    .resizable()
                    .scaledToFit()
                    .frame(width: entry.isStale ? 124 : 140)
                    .padding([.top, .trailing], -16)
                    .accessibilityHidden(true)
            }
        }
        // Widget nhỏ chỉ có một chỗ chạm: mở skill đầu bảng. Widget vừa: chạm từng phần.
        .widgetURL(isSmall ? entry.board?.top3.first.map { Self.link($0.key) } : nil)
    }

    /// Icon app 16, "HOT TODAY", bên phải ngày của bảng (bản nhỏ không có ngày).
    private var header: some View {
        HStack(spacing: 6) {
            Image("WidgetAppIcon")
                .resizable()
                .frame(width: 16, height: 16)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .accessibilityHidden(true)
            // Ngày của bảng ngay sau "HOT TODAY" với dấu " · " (bản nhỏ không có ngày).
            (Text(WL10n.choose("HOT TODAY", "XU HƯỚNG HÔM NAY")).foregroundStyle(WColor.textPrimary)
             + Text(!isSmall ? (entry.headerDate.map { " · \($0)" } ?? "") : "").foregroundStyle(WColor.textSecondary))
                .font(.custom("GeistMono-Medium", size: 11))
                .tracking(0.4)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private func content(top: WidgetBoard.Item?, rest: [WidgetBoard.Item]) -> some View {
        let name = top?.name ?? "skill-name-here"
        let score = top?.score.map(Self.score) ?? "0.000"
        let topBlock = Group {
            if isSmall {
                VStack(alignment: .leading, spacing: 0) {
                    Text(name)
                        .font(.custom("Geist-Medium", size: 16))
                        .foregroundStyle(WColor.textPrimary)
                        .lineLimit(1)
                    Text(score)
                        .font(.custom("Geist-SemiBold", size: 24))
                        .foregroundStyle(WColor.emberText)
                        .monospacedDigit()
                }
            } else {
                HStack(alignment: .lastTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name)
                            .font(.custom("Geist-Medium", size: 20))
                            .foregroundStyle(WColor.textPrimary)
                            .lineLimit(1)
                        if let repo = top?.repo ?? (top == nil ? "owner/repo" : nil) {
                            Text(repo)
                                .font(.custom("Geist-Regular", size: 12))
                                .foregroundStyle(WColor.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(score)
                        .font(.custom("Geist-SemiBold", size: 24))
                        .foregroundStyle(WColor.emberText)
                        .monospacedDigit()
                        .fixedSize()
                }
            }
        }
        .accessibilityElement(children: .combine)

        if !isSmall, let top { Link(destination: Self.link(top.key)) { topBlock } } else { topBlock }
        Rectangle().fill(WColor.border).frame(height: 1)
        VStack(alignment: .leading, spacing: isSmall ? 6 : 8) {
            ForEach(Array(rest.enumerated()), id: \.element.id) { i, item in
                let r = row(rank: item.rank ?? i + 2, name: item.name, score: item.score.map(Self.score) ?? "—")
                if isSmall { r } else { Link(destination: Self.link(item.key)) { r } }
            }
        }
    }

    private func row(rank: Int, name: String, score: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(String(format: "%02d", rank))
                .font(.custom("GeistMono-Medium", size: 11))
                .foregroundStyle(WColor.textSecondary)
            Text(name)
                .font(.custom(isSmall ? "Geist-Medium" : "Geist-Regular", size: isSmall ? 12 : 14))
                .foregroundStyle(WColor.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(score)
                .font(.custom("Geist-Medium", size: isSmall ? 12 : 14))
                .foregroundStyle(WColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    static func link(_ key: String) -> URL {
        let path = key.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? key
        return URL(string: "skillrank://skill/\(path)") ?? URL(constant: "skillrank://today")
    }

    /// Luôn 3 số lẻ, đúng số trong latest.json (8.770).
    static func score(_ v: Double) -> String { String(format: "%.3f", v) }
}


// MARK: - Màn khóa

/// Widget màn khóa (Vu 25/12): bản chữ nhật là skill số 1 với điểm, rồi số 2; bản một dòng là skill số 1 và điểm.
/// Cùng nguồn dữ liệu với widget màn chính. Chữ hệ thống để iPhone tô theo kiểu màn khóa.
struct LockScreenTopWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TopSkillLock", provider: TopSkillsProvider()) { entry in
            LockScreenTopView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName(WL10n.choose("Top skill today", "Skill số 1 hôm nay"))
        .description(WL10n.choose("The #1 skill on today’s SkillRank board and its hot score.", "Skill số 1 trên bảng SkillRank hôm nay và điểm xu hướng của nó."))
        .supportedFamilies([.accessoryRectangular, .accessoryInline])
    }
}

struct LockScreenTopView: View {
    let entry: TopSkillsEntry
    @Environment(\.widgetFamily) private var family

    private var top: [WidgetBoard.Item] { entry.board?.top3 ?? [] }

    var body: some View {
        Group {
            if family == .accessoryInline {
                inline
            } else {
                rectangular
            }
        }
        .widgetURL(top.first.map { TopSkillsView.link($0.key) } ?? URL(string: "skillrank://today"))
    }

    @ViewBuilder
    private var inline: some View {
        if let first = top.first {
            Text("#1 \(first.name) · \(first.score.map(TopSkillsView.score) ?? "—")")
        } else {
            Text(WL10n.choose("SkillRank: open to load the board", "SkillRank: mở app để tải bảng"))
        }
    }

    @ViewBuilder
    private var rectangular: some View {
        if entry.isPlaceholder {
            VStack(alignment: .leading, spacing: 1) {
                Text("skill-name").font(.headline)
                Text("0.000").font(.body)
                Text("#2 skill-name").font(.caption)
            }
            .redacted(reason: .placeholder)
        } else if let first = top.first {
            VStack(alignment: .leading, spacing: 1) {
                Text(first.name)
                    .font(.headline)
                    .widgetAccentable()
                    .lineLimit(1)
                Text("#1 · \(first.score.map(TopSkillsView.score) ?? "—")")
                    .font(.body)
                    .monospacedDigit()
                    .lineLimit(1)
                if top.count > 1 {
                    let second = top[1]
                    Text("#2 \(second.name) · \(second.score.map(TopSkillsView.score) ?? "—")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else {
            Text(WL10n.openToLoad)
                .font(.caption)
        }
    }
}
