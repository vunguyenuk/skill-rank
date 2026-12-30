import XCTest
@testable import SkillRankCore

@MainActor
final class BoardDecodingTests: XCTestCase {
    func testUnknownAndMissingFieldsDoNotBreakTheBoard() throws {
        let json = """
        {"date":"2026-12-23","newFieldFromCollector":{"a":1},
         "skills":[
           {"key":"a/b/one","name":"one","rank":1,"score":2.5,"safety":"checked","extra":true},
           {"key":"a/b/two","name":"two"},
           {"name":"broken, no key"},
           {"key":"a/b/three","name":"three","score":"not a number","fields":"Design"}
         ],
         "missing":[{"source":"github"}, 42]}
        """
        let board = try JSONDecoder().decode(Board.self, from: Data(json.utf8))
        XCTAssertEqual(board.skills.map(\.key), ["a/b/one", "a/b/two", "a/b/three"])
        XCTAssertEqual(board.skills[0].score, 2.5)
        XCTAssertFalse(board.skills[0].isUnchecked)
        // Không rõ đã kiểm an toàn thì coi là chưa kiểm.
        XCTAssertTrue(board.skills[1].isUnchecked)
        XCTAssertEqual(board.skills[2].score, 0)
        XCTAssertEqual(board.skills[2].fields, [])
        XCTAssertEqual(board.generatedAt, "")
        XCTAssertEqual(board.missing.map(\.source), ["github"])
        XCTAssertNil(board.skills[0].skillFile)

        // Những gì bộ gom đọc từ SKILL.md (30/12): giữ đúng chữ tác giả, thiếu thì để trống.
        let withFile = try JSONDecoder().decode(Board.self, from: Data("""
        {"date":"2026-12-30","skills":[{"key":"a/b/one","name":"one",
         "skillFile":{"compatibility":"Claude Code","license":null,"allowedTools":["Bash","Read"],"shellCommands":3}}]}
        """.utf8))
        let facts = try XCTUnwrap(withFile.skills[0].skillFile)
        XCTAssertEqual(facts.compatibility, "Claude Code")
        XCTAssertNil(facts.license)
        XCTAssertEqual(facts.allowedTools, ["Bash", "Read"])
        XCTAssertEqual(facts.shellCommands, 3)
        XCTAssertEqual(facts.scriptFiles, 0)

        // history.json từ 30/12 có thêm lượt cài từng ngày; ngày cũ không có vẫn đọc được.
        let history = try JSONDecoder().decode(BoardHistory.self, from: Data("""
        {"date":"2026-12-30","days":["2026-12-29","2026-12-30"],"skills":{"a/b/one":{
         "2026-12-29":{"rank":2,"score":1.5},
         "2026-12-30":{"rank":1,"score":2.5,"installs":1200,"gain":40,"gainBasis":"installs"}}}}
        """.utf8))
        XCTAssertNil(history.skills["a/b/one"]?["2026-12-29"]?.installs)
        XCTAssertEqual(history.skills["a/b/one"]?["2026-12-30"]?.installs, 1200)
        XCTAssertEqual(history.skills["a/b/one"]?["2026-12-30"]?.gainBasis, "installs")
    }

    func testAuditResultsAreReadAsGivenAndFailsAreFlagged() throws {
        let json = """
        {"date":"2026-12-24","skills":[
          {"key":"a/b/ok","name":"ok","audit":{"state":"audited","results":[
            {"provider":"Gen Agent Trust Hub","status":"pass","summary":"No risky behaviour found.","auditedAt":"2026-12-21T09:12:00.000Z","riskLevel":"NONE"},
            {"provider":"Socket","status":"warn"},
            {"status":"pass"}]}},
          {"key":"a/b/bad","name":"bad","audit":{"state":"audited","results":[{"provider":"Snyk","status":"FAIL"}]}},
          {"key":"a/b/new","name":"new","audit":{"state":"not-audited","results":[]}},
          {"key":"a/b/none","name":"none"}
        ]}
        """
        let board = try JSONDecoder().decode(Board.self, from: Data(json.utf8))
        let ok = board.skills[0].audit!
        XCTAssertEqual(ok.state, "audited")
        XCTAssertEqual(ok.results.map(\.provider), ["Gen Agent Trust Hub", "Socket"])
        XCTAssertEqual(ok.results[0].riskLevel, "NONE")
        XCTAssertNil(ok.results[1].summary)
        XCTAssertFalse(board.skills[0].hasFailedAudit)
        XCTAssertTrue(board.skills[1].hasFailedAudit)
        XCTAssertEqual(board.skills[2].audit?.results.count, 0)
        XCTAssertNil(board.skills[3].audit)
        // Lưu xuống máy rồi đọc lại vẫn giữ kết quả kiểm (để hiện khi mất mạng).
        let again = try JSONDecoder().decode(Board.self, from: JSONEncoder().encode(board))
        XCTAssertEqual(again.skills[0].audit, ok)
    }

    func testBoardWithoutDateIsRejected() {
        XCTAssertThrowsError(try JSONDecoder().decode(Board.self, from: Data(#"{"skills":[]}"#.utf8)))
    }

    func testHistoryKeepsGoodPointsWhenOneIsBroken() throws {
        let json = #"{"date":"2026-12-23","days":["2026-12-22","2026-12-23"],"skills":{"a/b/one":{"2026-12-22":{"rank":3,"score":1.2},"2026-12-23":{"rank":"x"}}}}"#
        let h = try JSONDecoder().decode(BoardHistory.self, from: Data(json.utf8))
        XCTAssertEqual(h.skills["a/b/one"]?.count, 1)
        XCTAssertEqual(h.skills["a/b/one"]?["2026-12-22"]?.rank, 3)
    }

    /// Tệp thật của bộ gom hôm nay. CI tải về trước khi chạy và đặt FIXTURE_DIR.
    func testTodaysRealFilesDecode() throws {
        guard let dir = ProcessInfo.processInfo.environment["FIXTURE_DIR"] else {
            throw XCTSkip("FIXTURE_DIR not set; CI downloads latest.json and history.json")
        }
        let latest = try Data(contentsOf: URL(fileURLWithPath: dir).appendingPathComponent("latest.json"))
        let board = try JSONDecoder().decode(Board.self, from: latest)
        XCTAssertFalse(board.skills.isEmpty)
        XCTAssertFalse(board.generatedAt.isEmpty)
        XCTAssertNotNil(BoardStore.nextBoardExpected(after: board.generatedAt))
        // Không skill nào bị bỏ vì đọc lỗi: số skill đọc được bằng số phần tử trong tệp.
        let raw = try JSONSerialization.jsonObject(with: latest) as? [String: Any]
        XCTAssertEqual(board.skills.count, (raw?["skills"] as? [Any])?.count)
        let history = try Data(contentsOf: URL(fileURLWithPath: dir).appendingPathComponent("history.json"))
        let h = try JSONDecoder().decode(BoardHistory.self, from: history)
        XCTAssertFalse(h.date.isEmpty)
    }
}

@MainActor
final class FetchDecisionTests: XCTestCase {
    private func utc(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }

    func testNextBoardIsQuarterPastMidnightUTCTheNextDay() {
        XCTAssertEqual(BoardStore.nextBoardExpected(after: "2026-12-23T00:02:11.123Z"), utc("2026-12-24T00:15:00Z"))
        XCTAssertEqual(BoardStore.nextBoardExpected(after: "2026-12-23T02:17:49Z"), utc("2026-12-24T00:15:00Z"))
        XCTAssertNil(BoardStore.nextBoardExpected(after: "not a date"))
    }

    func testStaleBoardUsesGenerationTimeNotLastDownload() {
        let made = "2026-12-23T00:02:11.123Z"
        XCTAssertFalse(BoardStore.isBoardStale(generatedAt: made, now: utc("2026-12-24T00:14:59Z")))
        XCTAssertTrue(BoardStore.isBoardStale(generatedAt: made, now: utc("2026-12-24T00:15:00Z")))
        XCTAssertTrue(BoardStore.isBoardStale(generatedAt: "", now: utc("2026-12-24T00:15:00Z")))
    }

    func testAsksOnlyWhenANewBoardCanExist() {
        let made = "2026-12-23T00:02:11.123Z"
        XCTAssertFalse(BoardStore.shouldAsk(force: false, generatedAt: made, isOffline: false, now: utc("2026-12-23T12:00:00Z")))
        XCTAssertFalse(BoardStore.shouldAsk(force: false, generatedAt: made, isOffline: false, now: utc("2026-12-24T00:14:59Z")))
        XCTAssertTrue(BoardStore.shouldAsk(force: false, generatedAt: made, isOffline: false, now: utc("2026-12-24T00:15:00Z")))
    }

    func testAlwaysAsksWhenForcedOfflineOrWithoutABoard() {
        let now = utc("2026-12-23T12:00:00Z")
        XCTAssertTrue(BoardStore.shouldAsk(force: true, generatedAt: "2026-12-23T00:02:11Z", isOffline: false, now: now))
        XCTAssertTrue(BoardStore.shouldAsk(force: false, generatedAt: "2026-12-23T00:02:11Z", isOffline: true, now: now))
        XCTAssertTrue(BoardStore.shouldAsk(force: false, generatedAt: nil, isOffline: false, now: now))
        XCTAssertTrue(BoardStore.shouldAsk(force: false, generatedAt: "", isOffline: false, now: now))
    }
}

@MainActor
final class SavedMergeTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private func at(_ minutes: Double) -> Date { t0.addingTimeInterval(minutes * 60) }
    private func item(_ key: String, _ m: Double, name: String? = nil) -> SavedSkill {
        SavedSkill(key: key, name: name ?? key, publisher: nil, summary: "s", savedAt: at(m), fields: ["Design"])
    }

    func testUnionOfBothDevicesNewestFirst() {
        let r = SavedSkills.merge(local: [item("a/x/one", 1)], localRemoved: [:],
                                  cloud: [.init(key: "a/x/two", savedAt: at(5))], cloudRemoved: [:], now: at(10))
        XCTAssertEqual(r.items.map(\.key), ["a/x/two", "a/x/one"])
        // Skill chỉ có trên iCloud: tạm hiện phần cuối của khóa làm tên.
        XCTAssertEqual(r.items[0].name, "two")
    }

    func testRemovalOnOtherDeviceSticks() {
        let r = SavedSkills.merge(local: [item("a/x/one", 1)], localRemoved: [:],
                                  cloud: [], cloudRemoved: ["a/x/one": at(3)], now: at(10))
        XCTAssertTrue(r.items.isEmpty)
        XCTAssertEqual(r.removed["a/x/one"], at(3))
    }

    func testSavingAgainAfterRemovalWins() {
        let r = SavedSkills.merge(local: [item("a/x/one", 8)], localRemoved: [:],
                                  cloud: [], cloudRemoved: ["a/x/one": at(3)], now: at(10))
        XCTAssertEqual(r.items.map(\.key), ["a/x/one"])
        XCTAssertNil(r.removed["a/x/one"])
    }

    func testSameSkillKeepsEarliestSaveAndLocalText() {
        let r = SavedSkills.merge(local: [item("a/x/one", 6, name: "One")], localRemoved: [:],
                                  cloud: [.init(key: "a/x/one", savedAt: at(2))], cloudRemoved: [:], now: at(10))
        XCTAssertEqual(r.items.count, 1)
        XCTAssertEqual(r.items[0].savedAt, at(2))
        XCTAssertEqual(r.items[0].name, "One")
    }

    func testOldRemoveMarkersExpireAfter90Days() {
        let r = SavedSkills.merge(local: [], localRemoved: ["a/x/old": at(0)], cloud: [], cloudRemoved: [:],
                                  now: at(91 * 24 * 60))
        XCTAssertTrue(r.removed.isEmpty)
    }
}

final class NotificationTimeTests: XCTestCase {
    private let day = ISO8601DateFormatter().date(from: "2026-12-23T12:00:00Z")!
    private func tz(_ id: String) -> TimeZone { TimeZone(identifier: id)! }

    func testVietnamStartsAt715AndKeepsFigmaPresets() {
        let vn = tz("Asia/Ho_Chi_Minh")
        XCTAssertEqual(DailyNotification.earliestAllowed(in: vn, on: day), 7 * 60 + 15)
        XCTAssertEqual(DailyNotification.presets(in: vn, on: day), [480, 540, 720, 1080])
        XCTAssertEqual(DailyNotification.boardOutPreset(in: vn, on: day), 480)
        XCTAssertFalse(DailyNotification.isAllowed(7 * 60, in: vn, on: day))
    }

    func testJapanStartsAt915() {
        let jp = tz("Asia/Tokyo")
        XCTAssertEqual(DailyNotification.earliestAllowed(in: jp, on: day), 9 * 60 + 15)
        XCTAssertEqual(DailyNotification.presets(in: jp, on: day), [555, 720, 1080])
        XCTAssertEqual(DailyNotification.boardOutPreset(in: jp, on: day), 555)
        XCTAssertEqual(DailyNotification.clamped(480, in: jp, on: day), 555)
    }

    func testAmericasCanPickAnyTime() {
        let la = tz("America/Los_Angeles")
        XCTAssertEqual(DailyNotification.earliestAllowed(in: la, on: day), 0)
        XCTAssertEqual(DailyNotification.presets(in: la, on: day), [480, 540, 720, 1080])
        XCTAssertNil(DailyNotification.boardOutPreset(in: la, on: day))
        XCTAssertEqual(DailyNotification.clamped(480, in: la, on: day), 480)
    }
}

final class OverlapTests: XCTestCase {
    private func item(_ key: String, _ summary: String) -> SavedSkill {
        SavedSkill(key: key, name: key, publisher: nil, summary: summary, savedAt: Date(), fields: nil)
    }

    func testFindsTheFigmaPairAndIgnoresUnrelatedSkills() {
        let items = [
            item("web-design-guidelines", "Audits UI code against Vercel interface guidelines"),
            item("ui-ux-pro-max", "UI/UX design guidance for web and mobile apps"),
            item("grill-me", "A relentless interview to sharpen a plan or design"),
            item("brainstorming", "Explores intent and requirements before building"),
        ]
        let pair = Overlap.bestPair(in: items)
        XCTAssertEqual(Set([pair?.0.key, pair?.1.key]), ["web-design-guidelines", "ui-ux-pro-max"])
        XCTAssertEqual(pair?.shared, ["design", "ui", "web"])
        XCTAssertEqual(Overlap.list(pair?.shared ?? []), "design, UI and web")
    }

    func testNoHintWhenFewerThanThreeWordsMatch() {
        let items = [item("grill-me", "A relentless interview to sharpen a plan or design"),
                     item("brainstorming", "Explores intent and requirements before building")]
        XCTAssertNil(Overlap.bestPair(in: items))
    }
}

final class DailyMessageTests: XCTestCase {
    private func board(_ skills: String, firstDay: Bool = false) throws -> Board {
        try JSONDecoder().decode(Board.self, from: Data("""
        {"date":"2026-12-24","generatedAt":"2026-12-24T00:02:00.000Z","firstDay":\(firstDay),"skills":[\(skills)]}
        """.utf8))
    }

    func testNewTopTenSkillIsNamedWithExactRankAndScore() throws {
        // Số thật của bảng 24/12: domain-modeling hạng 9, 8.408, hôm qua chưa có trên bảng.
        let b = try board("""
        {"key":"a#frontend-design","name":"frontend-design","rank":1,"score":9.244,"rankChange":0,"isNew":false},
        {"key":"m#domain-modeling","name":"domain-modeling","rank":9,"score":8.408,"rankChange":null,"isNew":true},
        {"key":"m#grill-with-docs","name":"grill-with-docs","rank":10,"score":8.393,"rankChange":-1,"isNew":false},
        {"key":"v#web-design","name":"web-design-guidelines","rank":12,"score":8.296,"rankChange":3,"isNew":false}
        """)
        let m = try XCTUnwrap(DailyNotification.message(for: b))
        XCTAssertEqual(m.title, "New in the top 10: domain-modeling")
        XCTAssertEqual(m.body, "Up to #9 today with a hot score of 8.408. See why it’s rising.")
        XCTAssertEqual(m.skillKey, "m#domain-modeling")
    }

    func testClimbingIntoTopTenCountsAndExtraSkillsAreSummed() throws {
        let b = try board("""
        {"key":"x","name":"climber","rank":4,"score":8.77,"rankChange":9,"isNew":false},
        {"key":"y","name":"newcomer","rank":7,"score":8.5,"rankChange":null,"isNew":true},
        {"key":"z","name":"bad","rank":2,"score":9,"rankChange":null,"isNew":true,
         "audit":{"state":"audited","results":[{"provider":"Snyk","status":"fail"}]}}
        """)
        let m = try XCTUnwrap(DailyNotification.message(for: b))
        XCTAssertEqual(m.title, "New in the top 10: climber and 1 more")
        XCTAssertEqual(m.body, "Up to #4 today with a hot score of 8.77. See why it’s rising.")
    }

    func testNothingNewOrFirstBoardSendsNothing() throws {
        XCTAssertNil(DailyNotification.message(for: try board("""
        {"key":"x","name":"steady","rank":3,"score":8,"rankChange":-2,"isNew":false},
        {"key":"y","name":"outside","rank":11,"score":7,"rankChange":null,"isNew":true}
        """)))
        XCTAssertNil(DailyNotification.message(for: try board("""
        {"key":"x","name":"first","rank":1,"score":8,"rankChange":null,"isNew":false}
        """, firstDay: true)))
    }

    func testFiresOnlyLaterTodayWhileThisBoardIsNewest() throws {
        let vn = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = vn
        let at730 = cal.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 7, minute: 30))!
        let fire = DailyNotification.fireDate(for: "2026-12-24", minute: 8 * 60, now: at730, in: vn)
        XCTAssertEqual(fire, cal.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 8)))
        // Giờ đã qua thì không gửi muộn.
        let at830 = cal.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 8, minute: 30))!
        XCTAssertNil(DailyNotification.fireDate(for: "2026-12-24", minute: 8 * 60, now: at830, in: vn))
        // Bảng hôm qua không gửi vào hôm nay.
        XCTAssertNil(DailyNotification.fireDate(for: "2026-12-23", minute: 8 * 60, now: at730, in: vn))
    }
}


final class SavedWatchTests: XCTestCase {
    private func board(_ date: String, _ results: String) throws -> Board {
        try JSONDecoder().decode(Board.self, from: Data("""
        {"date":"\(date)","skills":[{"key":"a#skill","name":"my-skill","rank":3,"score":8.1,
         "audit":{"state":"audited","results":[\(results)]}}]}
        """.utf8))
    }

    func testFirstSightIsRememberedNotAlerted() throws {
        let b = try board("2026-12-25", #"{"provider":"Snyk","status":"warn"}"#)
        let r = SavedWatch.check(board: b, savedKeys: ["a#skill"], seen: [:])
        XCTAssertTrue(r.alerts.isEmpty)
        XCTAssertEqual(r.seen["a#skill"], ["Snyk": "warn"])
        // Skill người dùng tắt ở Settings › Daily updates thì không được kiểm.
        XCTAssertEqual(SavedWatch.watchedKeys(["a#one", "b#two", "c#three"], excluded: ["b#two"]), ["a#one", "c#three"])
        XCTAssertEqual(SavedWatch.watchedKeys(["a#one"], excluded: []), ["a#one"])
        let raw = SavedWatch.encodeExcluded(["owner/repo#b", "owner/repo#a"])
        XCTAssertEqual(SavedWatch.decodeExcluded(raw), ["owner/repo#a", "owner/repo#b"])
        XCTAssertEqual(SavedWatch.decodeExcluded(""), [])
    }

    func testPassToFailAlertsWithExactProvider() throws {
        let b = try board("2026-12-26", #"{"provider":"Snyk","status":"warn"},{"provider":"Socket","status":"fail"},{"provider":"Runlayer","status":"pass"}"#)
        let seen: SavedWatch.Seen = ["a#skill": ["Snyk": "pass", "Socket": "pass", "Runlayer": "pass"]]
        let r = SavedWatch.check(board: b, savedKeys: ["a#skill"], seen: seen)
        let a = try XCTUnwrap(r.alerts.first)
        XCTAssertEqual(a.title, "Safety check changed: my-skill")
        XCTAssertEqual(a.body, "Socket (and 1 more) now says Fail on skills.sh. Review the warning in Saved before you use it.")
        XCTAssertEqual(a.skillKey, "a#skill")
    }

    func testSameWarnAgainAndUnsavedSkillsStayQuiet() throws {
        let b = try board("2026-12-26", #"{"provider":"Snyk","status":"warn"}"#)
        XCTAssertTrue(SavedWatch.check(board: b, savedKeys: ["a#skill"], seen: ["a#skill": ["Snyk": "warn"]]).alerts.isEmpty)
        let r = SavedWatch.check(board: b, savedKeys: [], seen: ["a#skill": ["Snyk": "pass"]])
        XCTAssertTrue(r.alerts.isEmpty)
        XCTAssertTrue(r.seen.isEmpty)
    }
}



final class SafetyNoticeContractTests: XCTestCase {
    // Cùng contract backend: skill warn/fail không còn ở skills, chỉ ở safetyNotices.
    private func board(_ date: String = "2026-12-26", status: String = "warn") throws -> Board {
        try JSONDecoder().decode(Board.self, from: Data("""
        {"date":"\(date)","skills":[],"safetyNotices":[
          {"key":"figma-tools/figma-auto-layout-pro#figma-auto-layout-pro","name":"figma-auto-layout-pro",
           "skillsShId":"figma-tools/figma-auto-layout-pro/figma-auto-layout-pro",
           "observedAt":"2026-12-26T00:10:05.000Z",
           "audit":{"state":"audited","results":[{"provider":"Snyk","status":"\(status)"}]}}]}
        """.utf8))
    }

    private let key = "figma-tools/figma-auto-layout-pro#figma-auto-layout-pro"

    func testWarnFromSeparateFeedAlertsEvenWhenSkillIsMissing() throws {
        let b = try board()
        XCTAssertTrue(b.skills.isEmpty)
        XCTAssertNotNil(b.safetyNotice(for: key))
        let result = SavedWatch.check(board: b, savedKeys: [key], seen: [key: ["Snyk": "pass"]])
        XCTAssertEqual(result.alerts.first?.skillKey, key)
        XCTAssertEqual(result.seen[key]?["Snyk"], "warn")
        let cached = try JSONDecoder().decode(Board.self, from: JSONEncoder().encode(b))
        XCTAssertEqual(cached.safetyNotices, b.safetyNotices)
    }

    func testFirstWarningForSavedSkillAlertsAndRetainedWarningDoesNotRepeat() throws {
        let b = try board()
        let first = SavedWatch.check(board: b, savedKeys: [key], seen: [:])
        XCTAssertEqual(first.alerts.count, 1)
        XCTAssertTrue(SavedWatch.check(board: try board("2026-12-27"), savedKeys: [key], seen: first.seen).alerts.isEmpty)
    }

    func testWarningToFailAlertsAndUnsavedNeverAlerts() throws {
        let b = try board(status: "fail")
        let result = SavedWatch.check(board: b, savedKeys: [key], seen: [key: ["Snyk": "warn"]])
        XCTAssertEqual(result.alerts.count, 1)
        XCTAssertTrue(SavedWatch.check(board: b, savedKeys: [], seen: [:]).alerts.isEmpty)
        XCTAssertTrue(SavedWatch.check(board: try board(), savedKeys: [key], seen: result.seen).alerts.isEmpty)
    }

    func testOlderBoardWithoutFeedStillDecodesAndKeepsSeen() throws {
        let b = try JSONDecoder().decode(Board.self, from: Data(#"{"date":"2026-12-25","skills":[]}"#.utf8))
        XCTAssertTrue(b.safetyNotices.isEmpty)
        let seen = [key: ["Snyk": "pass"]]
        XCTAssertEqual(SavedWatch.check(board: b, savedKeys: [key], seen: seen).seen, seen)
    }
}


final class LanguagePreferenceTests: XCTestCase {
    func testSystemAndExplicitLanguageResolution() {
        XCTAssertEqual(L10n.resolved("system", preferred: ["vi-VN", "en-US"]), "vi")
        XCTAssertEqual(L10n.resolved("system", preferred: ["ja-JP", "vi-VN"]), "vi")
        XCTAssertEqual(L10n.resolved("en", preferred: ["vi-VN"]), "en")
        XCTAssertEqual(L10n.resolved("vi", preferred: ["en-US"]), "vi")
        XCTAssertEqual(L10n.resolved("system", preferred: ["ja-JP"]), "en")
        XCTAssertEqual(L10n.t("Today", language: "vi"), "Hôm nay")
        XCTAssertEqual(L10n.t("Privacy Policy", language: "vi"), "Chính sách quyền riêng tư")
        XCTAssertEqual(L10n.t("Today", language: "en"), "Today")
    }
}


final class ScorePlotWindowTests: XCTestCase {
    func testShortHistoryFillsPlotWithoutFabricatingPoints() {
        let inputs: [Double?] = Array(repeating: nil, count: 26) + [9.1, 9.2, 9.05, 9.23]
        let window = ScorePlotWindow(inputs)
        XCTAssertEqual(window.startIndex, 26)
        XCTAssertEqual(window.values, [9.1, 9.2, 9.05, 9.23])
    }

    func testKeepsInteriorAndLatestMissingDays() {
        let window = ScorePlotWindow([nil, nil, 7, nil, 8, nil])
        XCTAssertEqual(window.startIndex, 2)
        XCTAssertEqual(window.values, [7, nil, 8, nil])
    }

    func testSingleAndNoScore() {
        XCTAssertEqual(ScorePlotWindow([nil, 3]).values, [3])
        XCTAssertNil(ScorePlotWindow([nil, nil]).startIndex)
        XCTAssertTrue(ScorePlotWindow([nil, nil]).values.isEmpty)
        XCTAssertTrue(ScorePlotWindow([]).values.isEmpty)
    }
}

// Apple Skills quality-hardening regression suite. Every case exercises the production policy.
@MainActor
final class HardeningRegressionTests: XCTestCase {
    private func board(_ day: String = "2026-12-26", _ time: String = "00:10:00Z", score: Double = 2) throws -> Board {
        try JSONDecoder().decode(Board.self, from: Data("""
        {"date":"\(day)","generatedAt":"\(day)T\(time)","skills":[{"key":"a#skill","name":"skill","rank":1,"score":\(score),"isNew":true}]}
        """.utf8))
    }

    func testResaveWinsAgainstOldCloudEntryAndTombstone() {
        let old = Date(timeIntervalSince1970: 100)
        let deletion = old.addingTimeInterval(10)
        let newer = old.addingTimeInterval(20)
        let item = SavedSkill(key: "a#skill", name: "Skill", publisher: nil, summary: nil, savedAt: newer, fields: nil)
        let result = SavedSkills.merge(local: [item], localRemoved: [:],
                                       cloud: [.init(key: item.key, savedAt: old)], cloudRemoved: [item.key: deletion], now: newer)
        XCTAssertEqual(result.items.count, 1)
        XCTAssertEqual(result.items.first?.operation, newer)
    }

    func testUndoKeepsOriginalOrderAndWinsAgainstInterveningDelete() {
        let old = Date(timeIntervalSince1970: 100)
        let deletion = old.addingTimeInterval(10)
        let undo = old.addingTimeInterval(20)
        let item = SavedSkill(key: "a#skill", name: "Skill", publisher: nil, summary: nil,
                              savedAt: old, lastSavedAt: undo, fields: nil)
        let merged = SavedSkills.merge(local: [], localRemoved: [item.key: deletion],
                                       cloud: [SavedSkills.entry(item)], cloudRemoved: [:], now: undo)
        XCTAssertEqual(merged.items.first?.savedAt, old)
        XCTAssertEqual(merged.items.first?.operation, undo)
        let deleted = SavedSkills.merge(local: [item], localRemoved: [item.key: undo.addingTimeInterval(1)],
                                        cloud: [], cloudRemoved: [:], now: undo.addingTimeInterval(2))
        XCTAssertTrue(deleted.items.isEmpty)
    }

    func testMergedClockSurvivesLegacyCloudRoundTrip() throws {
        let old = Date(timeIntervalSince1970: 100)
        let new = old.addingTimeInterval(20)
        let item = SavedSkill(key: "a#skill", name: "Skill", publisher: nil, summary: nil, savedAt: new, fields: nil)
        let merged = SavedSkills.merge(local: [item], localRemoved: [:], cloud: [.init(key: item.key, savedAt: old)], cloudRemoved: [:], now: new)
        let entry = try XCTUnwrap(merged.items.first.map(SavedSkills.entry))
        let decoded = try JSONDecoder().decode(SavedSkills.CloudEntry.self, from: JSONEncoder().encode(entry))
        XCTAssertEqual(decoded.operation, new)
        let legacy = try JSONDecoder().decode(SavedSkills.CloudEntry.self, from: Data(#"{"key":"legacy","savedAt":123}"#.utf8))
        XCTAssertEqual(legacy.operation, legacy.savedAt)
    }

    func testVersionGateRejectsRollbackAndInvalidIncoming() throws {
        let current = try board("2026-12-26", "00:10:00.500Z")
        XCTAssertFalse(BoardRevision.accepts(day: "2026-12-25", generatedAt: "2026-12-25T23:59:00Z", over: current.revision))
        XCTAssertFalse(BoardRevision.accepts(day: current.date, generatedAt: "2026-12-26T00:10:00Z", over: current.revision))
        XCTAssertTrue(BoardRevision.accepts(day: current.date, generatedAt: "2026-12-26T00:10:00.500Z", over: current.revision))
        XCTAssertTrue(BoardRevision.accepts(day: current.date, generatedAt: "2026-12-26T00:10:01Z", over: current.revision))
        XCTAssertTrue(BoardRevision.accepts(day: "2026-12-27", generatedAt: "2026-12-27T00:01:00Z", over: current.revision))
        XCTAssertFalse(BoardRevision.accepts(day: "2026-02-30", generatedAt: current.generatedAt, over: nil))
        XCTAssertFalse(BoardRevision.accepts(day: current.date, generatedAt: "", over: nil))
    }

    func testHistoryRejectsMismatchedSameDayPointsButKeepsGaps() throws {
        let current = try board()
        let wrong = BoardHistory(date: current.date, days: [current.date], skills: ["a#skill": [current.date: .init(rank: 1, score: 1)]])
        let right = BoardHistory(date: current.date, days: [current.date], skills: ["a#skill": [current.date: .init(rank: 1, score: 2)]])
        let gaps = BoardHistory(date: current.date, days: [current.date], skills: [:])
        XCTAssertFalse(BoardStore.historyMatches(wrong, board: current))
        XCTAssertTrue(BoardStore.historyMatches(right, board: current))
        XCTAssertTrue(BoardStore.historyMatches(gaps, board: current))
        XCTAssertFalse(BoardStore.historyMatches(right, board: try board("2026-12-27")))
    }

    func testHistoryWindowDoesNotDiscardNewerDaysOnOldInput() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let h = ScoreHistory(directory: dir)
        h.record(try board("2026-12-27"))
        h.record(try board("2026-12-26"))
        XCTAssertNotNil(h.days["2026-12-27"])
        XCTAssertNotNil(h.days["2026-12-26"])
    }

    func testDailyPlanUsesSameDayRevisionAndRejectsOlderPlan() throws {
        let first = try board("2026-12-26", "00:01:00Z", score: 1)
        let newer = try board("2026-12-26", "00:02:00Z", score: 2)
        let p1 = try XCTUnwrap(DailyNotification.nextPlan(for: first, previous: nil))
        let p2 = try XCTUnwrap(DailyNotification.nextPlan(for: newer, previous: p1))
        XCTAssertNotEqual(p1.message, p2.message)
        XCTAssertEqual(DailyNotification.nextPlan(for: first, previous: p2), p2)
        let legacy = try JSONDecoder().decode(DailyNotification.Plan.self, from: Data(#"{"boardDate":"2026-12-26"}"#.utf8))
        XCTAssertEqual(DailyNotification.nextPlan(for: newer, previous: legacy), p2)
    }

    func testSafetyOutboxRetriesAfterFailureAndDoesNotDuplicateAfterDelivery() throws {
        let key = "a#skill"
        let warning = try JSONDecoder().decode(Board.self, from: Data(#"{"date":"2026-12-26","skills":[],"safetyNotices":[{"key":"a#skill","name":"Skill","skillsShId":"a/skill","observedAt":"2026-12-26","audit":{"state":"audited","results":[{"provider":"Snyk","status":"warn"}]}}]}"#.utf8))
        var state = SavedWatch.DeliveryState()
        state.observe(board: warning, savedKeys: [key], enabled: true)
        let pending = try XCTUnwrap(state.pending[key])
        // Simulate add throwing: no acknowledgement, persist then re-launch.
        state = try JSONDecoder().decode(SavedWatch.DeliveryState.self, from: JSONEncoder().encode(state))
        state.observe(board: warning, savedKeys: [key], enabled: true)
        XCTAssertEqual(state.pending[key], pending)
        state.delivered(pending)
        state.observe(board: warning, savedKeys: [key], enabled: true)
        XCTAssertTrue(state.pending.isEmpty)
        var unsent = SavedWatch.DeliveryState()
        unsent.observe(board: warning, savedKeys: [key], enabled: true)
        unsent.observe(board: warning, savedKeys: [], enabled: true)
        XCTAssertTrue(unsent.pending.isEmpty)
        unsent.observe(board: warning, savedKeys: [key], enabled: false)
        XCTAssertTrue(unsent.pending.isEmpty)
    }

    func testCaptureFlagsAreInertInRelease() {
        #if DEBUG
        XCTAssertTrue(BoardStore.captureFlag("-ci-saved-compare", arguments: ["-ci-saved-compare"]))
        #else
        XCTAssertFalse(BoardStore.captureFlag("-ci-saved-compare", arguments: ["-ci-saved-compare"]))
        #endif
        XCTAssertFalse(BoardStore.captureFlag("-ci-saved-compare", arguments: []))
    }
}
