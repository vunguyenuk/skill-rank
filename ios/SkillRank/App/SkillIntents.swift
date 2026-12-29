import AppIntents
import Foundation

// Siri, Spotlight và app Phím tắt (Vu 25/12, "Làm cả 3"): "What's hot today" đọc 3 skill đầu bảng với điểm thật,
// "Open skill" mở trang chi tiết. Số lấy đúng từ latest.json (bản app đã lưu trong máy, hoặc tải mới nếu chưa có
// bảng hôm nay). Bỏ skill có bên kiểm ghi "fail" như màn Today.

enum IntentBoard {
    private static var cacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("latest-board.json")
    }

    /// Bảng trong máy nếu đã là bảng mới nhất có thể có; không thì tải lại. Lỗi mạng thì dùng bảng trong máy.
    static func load() async -> Board? {
        let cached = (try? Data(contentsOf: cacheURL)).flatMap { try? JSONDecoder().decode(Board.self, from: $0) }
        if let cached, let next = await BoardStore.nextBoardExpected(after: cached.generatedAt), next > Date() { return cached }
        var request = URLRequest(url: BoardStore.latestURL)
        request.timeoutInterval = BoardStore.requestTimeout
        if let (data, response) = try? await URLSession.shared.data(for: request),
           (response as? HTTPURLResponse)?.statusCode == 200,
           let board = try? JSONDecoder().decode(Board.self, from: data) {
            return board
        }
        return cached
    }

    static func visible(_ board: Board) -> [BoardSkill] {
        board.skills.filter { !$0.hasFailedAudit && board.safetyNotice(for: $0.key) == nil }.sorted { $0.rank < $1.rank }
    }

    static func score(_ x: Double) -> String { String(format: "%.3f", x) }
}

struct SkillEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Skill"
    static let defaultQuery = SkillQuery()

    let id: String
    let name: String
    let rank: Int
    let score: Double

    init(_ s: BoardSkill) {
        id = s.key; name = s.name; rank = s.rank; score = s.score
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "#\(rank) · hot score \(IntentBoard.score(score))")
    }
}

struct SkillQuery: EntityStringQuery {
    func entities(for identifiers: [SkillEntity.ID]) async throws -> [SkillEntity] {
        guard let board = await IntentBoard.load() else { return [] }
        return IntentBoard.visible(board).filter { identifiers.contains($0.key) }.map(SkillEntity.init)
    }

    func entities(matching string: String) async throws -> [SkillEntity] {
        guard let board = await IntentBoard.load() else { return [] }
        return IntentBoard.visible(board)
            .filter { $0.name.localizedCaseInsensitiveContains(string) }
            .map(SkillEntity.init)
    }

    func suggestedEntities() async throws -> [SkillEntity] {
        guard let board = await IntentBoard.load() else { return [] }
        return IntentBoard.visible(board).prefix(10).map(SkillEntity.init)
    }
}

struct WhatsHotIntent: AppIntent {
    static let title: LocalizedStringResource = "What’s hot today"
    static let description = IntentDescription("Tells you the top 3 skills on today’s SkillRank board, with their hot scores.")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let board = await IntentBoard.load() else {
            return .result(dialog: "I couldn’t load today’s board. Open SkillRank and try again.")
        }
        let stale = await BoardStore.isBoardStale(generatedAt: board.generatedAt)
        let top = IntentBoard.visible(board).prefix(3)
        guard !top.isEmpty else { return .result(dialog: "The latest available board has no skills.") }
        let lines = top.enumerated().map { i, s in "\(i + 1). \(s.name), hot score \(IntentBoard.score(s.score))" }
        if stale {
            return .result(dialog: "A newer board is due. Top skills on the last available board from \(board.date): \(lines.joined(separator: ". ")).")
        }
        return .result(dialog: "Top skills on SkillRank’s latest board: \(lines.joined(separator: ". ")).")
    }
}

struct OpenSkillIntent: AppIntent {
    static let title: LocalizedStringResource = "Open skill"
    static let description = IntentDescription("Opens a skill’s page on today’s SkillRank board.")

    @Parameter(title: "Skill")
    var skill: SkillEntity

    static var parameterSummary: some ParameterSummary { Summary("Open \(\.$skill)") }

    func perform() async throws -> some IntentResult & OpensIntent {
        let path = skill.id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? skill.id
        let url = URL(string: "skillrank://skill/\(path)") ?? URL(constant: "skillrank://today")
        return .result(opensIntent: OpenURLIntent(url))
    }
}

struct SkillRankShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: WhatsHotIntent(),
            phrases: [
                "What’s hot on \(.applicationName)",
                "What’s hot today on \(.applicationName)",
                "Show hot skills in \(.applicationName)",
            ],
            shortTitle: "What’s hot today",
            systemImageName: "flame"
        )
        AppShortcut(
            intent: OpenSkillIntent(),
            phrases: [
                "Open \(\.$skill) in \(.applicationName)",
                "Open a skill in \(.applicationName)",
            ],
            shortTitle: "Open skill",
            systemImageName: "doc.text.magnifyingglass"
        )
    }
}
