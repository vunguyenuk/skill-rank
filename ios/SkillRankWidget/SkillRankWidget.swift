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
    var body: some Widget { TopSkillsWidget() }
}

struct TopSkillsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TopSkills", provider: TopSkillsProvider()) { entry in
            TopSkillsView(entry: entry)
                .containerBackground(WColor.canvas, for: .widget)
        }
        .configurationDisplayName("Hot skills today")
        .description("The top 3 skills on today’s SkillRank board.")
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

    var boardDateLabel: String? {
        guard let raw = board?.date else { return nil }
        let p = DateFormatter()
        p.calendar = Calendar(identifier: .gregorian)
        p.locale = Locale(identifier: "en_US_POSIX")
        p.dateFormat = "yyyy-MM-dd"
        guard let d = p.date(from: raw) else { return raw }
        let o = DateFormatter()
        o.locale = Locale(identifier: "en_US")
        o.dateFormat = "MMM d"
        return o.string(from: d)
    }

    static func parse(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: s) ?? ISO8601DateFormatter().date(from: s)
    }
}

struct TopSkillsProvider: TimelineProvider {
    static let latestURL = URL(string: "https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/latest.json")!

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

// MARK: - Giao diện (màu và chữ của Teera, như app)

enum WColor {
    static let canvas = Color(dark: 0x161616, light: 0xFFFFFF)
    static let textPrimary = Color(dark: 0xF9FBFF, light: 0x0A0A0A)
    static let textSecondary = Color(dark: 0xCFCFCF, light: 0x565656)
    static let textTertiary = Color(dark: 0x8C8C8C, light: 0x767676)
    static let border = Color(dark: 0x232323, light: 0xECECEC)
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
        for name in ["Geist-Medium", "Geist-SemiBold", "GeistMono-Medium"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
        return true
    }()
}

struct TopSkillsView: View {
    let entry: TopSkillsEntry
    @Environment(\.widgetFamily) private var family

    init(entry: TopSkillsEntry) {
        _ = WidgetFonts.registered
        self.entry = entry
    }

    private var isSmall: Bool { family == .systemSmall }

    var body: some View {
        VStack(alignment: .leading, spacing: isSmall ? 8 : 10) {
            header
            if entry.isPlaceholder {
                ForEach(0..<3, id: \.self) { i in row(rank: i + 1, name: "skill-name-here", score: "0.000") }
                    .redacted(reason: .placeholder)
            } else if let board = entry.board, !board.top3.isEmpty {
                ForEach(Array(board.top3.enumerated()), id: \.element.id) { i, item in
                    let r = row(rank: item.rank ?? i + 1, name: item.name, score: item.score.map(Self.score) ?? "—")
                    if isSmall { r } else { Link(destination: Self.link(item.key)) { r } }
                }
            } else {
                Text("Open SkillRank to load today’s board.")
                    .font(.custom("Geist-Medium", size: 13))
                    .foregroundStyle(WColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Widget nhỏ chỉ có một chỗ chạm: mở skill đầu bảng. Widget vừa: chạm từng dòng.
        .widgetURL(isSmall ? entry.board?.top3.first.map { Self.link($0.key) } : nil)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text(isSmall ? "HOT TODAY" : "HOT SKILLS TODAY")
                .font(.custom("GeistMono-Medium", size: 11))
                .tracking(0.4)
                .foregroundStyle(WColor.textTertiary)
                .lineLimit(1)
            Spacer(minLength: 4)
            if entry.isStale, let label = entry.boardDateLabel {
                Text(label.uppercased())
                    .font(.custom("GeistMono-Medium", size: 11))
                    .tracking(0.4)
                    .foregroundStyle(WColor.textTertiary)
                    .lineLimit(1)
                    .accessibilityLabel("Board from \(label)")
            }
        }
    }

    private func row(rank: Int, name: String, score: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(String(format: "%02d", rank))
                .font(.custom("GeistMono-Medium", size: 11))
                .foregroundStyle(WColor.textTertiary)
            Text(name)
                .font(.custom("Geist-Medium", size: isSmall ? 13 : 15))
                .foregroundStyle(WColor.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(score)
                .font(.custom("Geist-SemiBold", size: isSmall ? 13 : 15))
                .foregroundStyle(WColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    static func link(_ key: String) -> URL {
        let path = key.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? key
        return URL(string: "skillrank://skill/\(path)") ?? URL(string: "skillrank://today")!
    }

    /// Như app: tối đa 3 chữ số thập phân, bỏ số 0 thừa (9.244, 1.5, 2).
    static func score(_ v: Double) -> String {
        var s = String(format: "%.3f", v)
        while s.contains(".") && (s.hasSuffix("0") || s.hasSuffix(".")) { s.removeLast() }
        return s
    }
}
