import XCTest
@testable import SkillRankCore

/// Bằng chứng thẩm định (02/01): 4 ô riêng, không gộp điểm; thiếu dữ liệu thì ghi rõ, không đoán, không điền 0.
@MainActor
final class EvidenceTests: XCTestCase {
    private func skill(_ extra: String) throws -> BoardSkill {
        let json = """
        {"date":"2027-01-02","skills":[{"key":"o/r/s","name":"s","repo":"o/r","rank":1,"score":8.0,"safety":"checked"\(extra.isEmpty ? "" : ",")\(extra)}]}
        """
        return try XCTUnwrap(JSONDecoder().decode(Board.self, from: Data(json.utf8)).skills.first)
    }

    func testSafetyUsesOnlyTheThreeScannersSkillsShShows() throws {
        let s = try skill("""
        "scans":{"state":"audited","results":[
          {"provider":"Gen Agent Trust Hub","status":"pass","auditedAt":"2027-01-01T05:07:18Z"},
          {"provider":"Socket","status":"pass","auditedAt":"2027-01-01T04:53:51Z"},
          {"provider":"Snyk","status":"pass","auditedAt":"2027-01-01T05:06:57Z"}],
         "notShownOnPage":[{"provider":"Runlayer","status":"fail","auditedAt":"2026-02-26T16:11:43Z"}],
         "sourceUrl":"https://skills.sh/o/r/s"}
        """)
        let fact = Evidence.safety(s)
        XCTAssertEqual(fact.level, .good)
        XCTAssertEqual(fact.value, "3 of 3 scanners found no issue")
        XCTAssertEqual(fact.detail, "skills.sh · scanned 01/01")
        XCTAssertEqual(fact.sourceURL?.absoluteString, "https://skills.sh/o/r/s")
    }

    func testSafetyWarnFailAndMissingAreStatedNotHidden() throws {
        let warn = try skill("""
        "scans":{"state":"audited","results":[{"provider":"Socket","status":"pass"},{"provider":"Snyk","status":"warn"}]}
        """)
        XCTAssertEqual(Evidence.safety(warn).level, .caution)
        XCTAssertEqual(Evidence.safety(warn).value, "1 of 3 scanners give a warning")
        let fail = try skill("""
        "audit":{"state":"audited","results":[{"provider":"Snyk","status":"fail"},{"provider":"Runlayer","status":"pass"}]}
        """)
        XCTAssertEqual(Evidence.safety(fail).level, .risk)
        let partial = try skill("""
        "scans":{"state":"audited","results":[{"provider":"Socket","status":"pass"},{"provider":"Snyk","status":"pass"}]}
        """)
        XCTAssertEqual(Evidence.safety(partial).level, .caution, "Two passes out of three is not the same as all three")
        XCTAssertTrue(Evidence.safety(partial).detail.hasPrefix("1 scanner has no result"))
        let none = try skill("")
        XCTAssertEqual(Evidence.safety(none).level, .unknown)
        XCTAssertEqual(Evidence.safety(none).value, "Not checked yet")
    }

    func testMaintenanceComesFromTheSkillFolderAndUnknownKeepsItsReason() throws {
        let active = try skill("""
        "maintenance":{"status":"known","path":"skills/s","lastCommit":"2026-12-30T10:00:00Z","commits90d":21,"commits90dMore":false,"sourceUrl":"https://github.com/o/r/commits/HEAD/skills/s","checkedAt":"2027-01-02T00:10:00Z"}
        """)
        XCTAssertEqual(Evidence.maintenance(active).level, .good)
        XCTAssertEqual(Evidence.maintenance(active).value, "21 changes in 90 days")
        XCTAssertTrue(Evidence.maintenance(active).detail.contains("last change 30 Dec 2026"))
        let quiet = try skill("""
        "maintenance":{"status":"known","lastCommit":"2026-09-03T10:00:00Z","commits90d":0,"checkedAt":"x"}
        """)
        XCTAssertEqual(Evidence.maintenance(quiet).level, .caution)
        XCTAssertEqual(Evidence.maintenance(quiet).value, "No changes in 90 days")
        let notGitHub = try skill("""
        "maintenance":{"status":"unknown","reason":"not a GitHub repository","checkedAt":"x"}
        """)
        XCTAssertEqual(Evidence.maintenance(notGitHub).level, .unknown)
        XCTAssertEqual(Evidence.maintenance(notGitHub).detail, "The skill is not in a GitHub repository")
        XCTAssertEqual(Evidence.maintenance(try skill("")).value, "Not checked yet")
    }

    func testCompatibilityIsTheAuthorsWordsAndTestedIsNeverClaimed() throws {
        let said = try skill("""
        "skillFile":{"compatibility":"Claude Code and Codex","allowedTools":[],"shellCommands":0,"scriptFiles":0}
        """)
        XCTAssertEqual(Evidence.compatibility(said).value, "Claude Code and Codex")
        XCTAssertEqual(Evidence.compatibility(said).level, .good)
        let silent = try skill("""
        "skillFile":{"compatibility":null,"allowedTools":[],"shellCommands":0,"scriptFiles":0}
        """)
        XCTAssertEqual(Evidence.compatibility(silent).level, .unknown)
        XCTAssertEqual(Evidence.compatibility(silent).detail, "SKILL.md does not say which tools it supports")
        XCTAssertEqual(Evidence.compatibility(try skill("")).detail, "SKILL.md has not been read yet")
        XCTAssertEqual(Evidence.tested(said).value, "Not tested yet")
        XCTAssertEqual(Evidence.all(said).count, 4, "Four separate facts, never one combined score")
    }

    func testSignalsDistinguishNotReadFromNotSeenAndQuoteTheLine() throws {
        let unread = Evidence.signalLines(try skill(""))
        XCTAssertEqual(unread.count, 6)
        XCTAssertTrue(unread.allSatisfy { $0.count == nil })
        let read = Evidence.signalLines(try skill("""
        "signals":{"checked":["terminal","network","secrets","writes-outside","obfuscated","ignore-rules"],"counts":{"terminal":2},
          "hits":[{"kind":"terminal","file":"skills/s/SKILL.md","line":42,"quote":"run `npx prettier --write`"}],"files":["skills/s/SKILL.md"]}
        """))
        XCTAssertEqual(read.first { $0.kind == "terminal" }?.count, 2)
        XCTAssertEqual(read.first { $0.kind == "terminal" }?.firstHit?.line, 42)
        XCTAssertEqual(read.first { $0.kind == "network" }?.count, 0, "Checked and not found is 0, not unknown")
    }

    func testVersionLinesNewestFirstWithMeasuredChanges() throws {
        let s = try skill("""
        "versions":[
          {"fingerprint":"sha256:c","firstSeen":"2027-01-05","path":"SKILL.md","signalCounts":{"terminal":3},"allowedTools":["Bash","Read"]},
          {"fingerprint":"sha256:b","firstSeen":"2027-01-03","path":"SKILL.md","signalCounts":{"terminal":1},"allowedTools":["Read"]},
          {"fingerprint":"sha256:a","firstSeen":"2027-01-02","path":"SKILL.md"}]
        """)
        let lines = Evidence.versionLines(s)
        XCTAssertEqual(lines.map(\.day), ["5 Jan 2027", "3 Jan 2027", "2 Jan 2027"])
        XCTAssertEqual(lines[0].summary, "SKILL.md changed · 2 more terminal lines · new tool permissions: Bash")
        XCTAssertEqual(lines[1].summary, "SKILL.md changed", "The oldest version has no counts to compare, so no change is claimed")
        XCTAssertEqual(lines[2].summary, "First version saved")
    }

    func testSavedSkillAlertsOnlyWhenANewVersionAddsTerminalOrTools() throws {
        func board(_ versions: String) throws -> Board {
            try JSONDecoder().decode(Board.self, from: Data("""
            {"date":"2027-01-03","generatedAt":"2027-01-03T00:10:00Z","skills":[{"key":"o/r/s","name":"s","rank":1,"score":1,
             "skillMd":{"fingerprint":"\(versions.contains("sha256:new") ? "sha256:new" : "sha256:old")","firstSeen":"2027-01-03","path":"SKILL.md"},
             "versions":[\(versions)]}]}
            """.utf8))
        }
        let old = #"{"fingerprint":"sha256:old","firstSeen":"2027-01-02","path":"SKILL.md","signalCounts":{"terminal":0},"allowedTools":[]}"#
        let first = SavedWatch.checkVersions(board: try board(old), savedKeys: ["o/r/s"], seen: [:])
        XCTAssertTrue(first.alerts.isEmpty, "First sight only remembers")
        XCTAssertEqual(first.seen["o/r/s"], "sha256:old")
        let risky = #"{"fingerprint":"sha256:new","firstSeen":"2027-01-03","path":"SKILL.md","signalCounts":{"terminal":2},"allowedTools":["Bash"]}"#
        let second = SavedWatch.checkVersions(board: try board(risky + "," + old), savedKeys: ["o/r/s"], seen: first.seen)
        XCTAssertEqual(second.alerts.count, 1)
        XCTAssertEqual(second.alerts.first?.title, "New SKILL.md: s")
        XCTAssertTrue(second.alerts.first?.body.contains("2 more terminal command lines") == true)
        XCTAssertTrue(second.alerts.first?.body.contains("Bash") == true)
        let harmless = #"{"fingerprint":"sha256:new","firstSeen":"2027-01-03","path":"SKILL.md","signalCounts":{"terminal":0},"allowedTools":[]}"#
        XCTAssertTrue(SavedWatch.checkVersions(board: try board(harmless + "," + old), savedKeys: ["o/r/s"], seen: first.seen).alerts.isEmpty,
                      "A wording-only change does not notify")
    }

    func testTrendingNeedsSevenFullDaysAndMostInstalledSortsByTotal() throws {
        let board = try JSONDecoder().decode(Board.self, from: Data("""
        {"date":"2027-01-07","skills":[
          {"key":"a","name":"a","rank":1,"score":9,"installs":100},
          {"key":"b","name":"b","rank":2,"score":8,"installs":900},
          {"key":"c","name":"c","rank":3,"score":7}]}
        """.utf8))
        let days = (1...7).map { String(format: "2027-01-%02d", $0) }
        var points: [String: [String: BoardHistory.HistoryPoint]] = ["a": [:], "b": [:]]
        for day in days { points["a"]![day] = .init(rank: 1, score: 1, installs: nil, gain: 10, gainBasis: "installs") }
        for day in days.dropFirst() { points["b"]![day] = .init(rank: 2, score: 1, installs: nil, gain: 50, gainBasis: "installs") }
        let history = BoardHistory(date: "2027-01-07", days: days, skills: points)
        XCTAssertEqual(ExploreRanking.sevenDayGain(key: "a", history: history), 70)
        XCTAssertNil(ExploreRanking.sevenDayGain(key: "b", history: history), "Six days is not a 7-day number")
        XCTAssertEqual(ExploreRanking.sorted(board.skills, by: .trending7, history: history).map(\.key), ["a"])
        XCTAssertEqual(ExploreRanking.sorted(board.skills, by: .mostInstalled, history: nil).map(\.key), ["b", "a"],
                       "A skill without an install number is left out, not counted as 0")
        XCTAssertEqual(ExploreRanking.daysWithDailyInstalls(history: history), 7)
    }

    func testSearchByTaskMatchesEveryWordAcrossNameDescriptionAndField() throws {
        let board = try JSONDecoder().decode(Board.self, from: Data("""
        {"date":"2027-01-02","skills":[
          {"key":"x","name":"remotion-studio","description":"Preview and edit your video","fields":["Design"]},
          {"key":"y","name":"grill-me","description":"A relentless interview to sharpen a plan","fields":["Product"]}]}
        """.utf8))
        XCTAssertEqual(board.skills.filter { SkillSearch.matches($0, query: "edit a video") }.map(\.key), ["x"])
        XCTAssertEqual(board.skills.filter { SkillSearch.matches($0, query: "plan product") }.map(\.key), ["y"])
        XCTAssertEqual(board.skills.filter { SkillSearch.matches($0, query: "") }.count, 2)
        XCTAssertEqual(SkillSearch.terms("Review the PR for me"), ["review", "pr"])
    }
}
