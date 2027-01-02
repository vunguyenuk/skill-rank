import Foundation

// Bằng chứng thẩm định của một skill (kế hoạch 01/01, Vu duyệt 02/01): An toàn, Duy trì, Tương thích, Đã thử.
// Bốn ô riêng, không gộp thành một điểm. Mọi chữ lấy thẳng từ latest.json của bộ gom;
// thiếu dữ liệu thì ghi rõ "chưa kiểm" / "không rõ" kèm lý do, không bao giờ đoán hay điền số 0.

enum EvidenceLevel: String, Equatable {
    case good, caution, risk, unknown
}

struct EvidenceFact: Equatable {
    let level: EvidenceLevel
    let title: String
    let value: String
    let detail: String
    /// Trang nguồn để người dùng tự đối chiếu (skills.sh, lịch sử commit trên GitHub, SKILL.md).
    var sourceURL: URL? = nil
}

enum Evidence {
    /// Ba dịch vụ quét mà trang skill của skills.sh đang hiện (đối chiếu 02/01/2027).
    static let shownScanners: [(name: String, match: String)] = [
        ("Gen Agent Trust Hub", "agent trust hub"), ("Socket", "socket"), ("Snyk", "snyk"),
    ]

    /// Kết quả của ba dịch vụ đang hiện: ưu tiên khối scans mới, bảng cũ thì lọc từ audit.
    static func shownScans(_ skill: BoardSkill) -> [AuditResult] {
        let raw = (skill.scans?.state == "audited" ? skill.scans?.results : nil) ?? skill.audit?.results ?? []
        return raw.filter { r in shownScanners.contains { r.provider.lowercased().contains($0.match) } }
    }

    // MARK: An toàn

    static func safety(_ skill: BoardSkill) -> EvidenceFact {
        let title = L10n.choose("Safety", "An toàn")
        let results = shownScans(skill)
        let source = (skill.scans?.sourceUrl).flatMap(URL.init(string:))
        guard !results.isEmpty else {
            let detail: String
            switch skill.scans?.state {
            case "not-audited": detail = L10n.choose("skills.sh has no scan for this skill yet", "skills.sh chưa quét skill này")
            case "unknown": detail = L10n.choose("skills.sh could not be read at the last run", "Lần chạy gần nhất không đọc được skills.sh")
            default: detail = L10n.choose("No scan result on today’s board", "Bảng hôm nay chưa có kết quả quét")
            }
            return EvidenceFact(level: .unknown, title: title, value: L10n.choose("Not checked yet", "Chưa kiểm"), detail: detail, sourceURL: source)
        }
        let statuses = results.map { $0.status.lowercased() }
        let fails = statuses.filter { $0 == "fail" }.count
        let warns = statuses.filter { $0 == "warn" }.count
        let passes = statuses.filter { $0 == "pass" }.count
        let total = shownScanners.count
        let when = latestScanDay(results).map { L10n.choose("skills.sh · scanned \($0)", "skills.sh · quét ngày \($0)") } ?? "skills.sh"
        if fails > 0 {
            return EvidenceFact(level: .risk, title: title,
                                value: L10n.choose("\(fails) of \(total) scanners report a problem", "\(fails)/\(total) dịch vụ quét báo có vấn đề"),
                                detail: when, sourceURL: source)
        }
        if warns > 0 {
            return EvidenceFact(level: .caution, title: title,
                                value: L10n.choose("\(warns) of \(total) scanners give a warning", "\(warns)/\(total) dịch vụ quét cảnh báo"),
                                detail: when, sourceURL: source)
        }
        if passes == total {
            return EvidenceFact(level: .good, title: title,
                                value: L10n.choose("\(total) of \(total) scanners found no issue", "\(total)/\(total) dịch vụ quét không thấy vấn đề"),
                                detail: when, sourceURL: source)
        }
        let missing = total - passes
        return EvidenceFact(level: .caution, title: title,
                            value: L10n.choose("\(passes) of \(total) scanners found no issue", "\(passes)/\(total) dịch vụ quét không thấy vấn đề"),
                            detail: L10n.choose("\(missing) scanner\(missing == 1 ? " has" : "s have") no result · ", "\(missing) dịch vụ chưa có kết quả · ") + when,
                            sourceURL: source)
    }

    /// Ngày quét gần nhất trong các kết quả, dạng dd/MM như trang skills.sh.
    static func latestScanDay(_ results: [AuditResult]) -> String? {
        let days = results.compactMap { $0.auditedAt.flatMap(isoDay) }
        guard let last = days.max() else { return nil }
        let parts = last.split(separator: "-")
        guard parts.count == 3 else { return nil }
        return "\(parts[2])/\(parts[1])"
    }

    // MARK: Duy trì

    static func maintenance(_ skill: BoardSkill) -> EvidenceFact {
        let title = L10n.choose("Maintenance", "Duy trì")
        guard let m = skill.maintenance else {
            return EvidenceFact(level: .unknown, title: title, value: L10n.choose("Not checked yet", "Chưa kiểm"),
                                detail: L10n.choose("GitHub · skill folder · first check at the next 7:00 run", "GitHub · thư mục skill · kiểm lần đầu lúc 7:00 sáng mai"))
        }
        let source = m.sourceUrl.flatMap(URL.init(string:))
        if m.status == "known", let commits = m.commits90d {
            let last = m.lastCommit.flatMap(isoDay).map(displayDay)
            let lastText = last.map { L10n.choose("last change \($0)", "sửa lần cuối \($0)") }
            let count = m.commits90dMore ? "\(commits)+" : "\(commits)"
            if commits > 0 {
                return EvidenceFact(level: .good, title: title,
                                    value: L10n.choose("\(count) change\(commits == 1 ? "" : "s") in 90 days", "\(count) lần sửa trong 90 ngày"),
                                    detail: ["GitHub · " + L10n.choose("skill folder", "thư mục skill"), lastText].compactMap { $0 }.joined(separator: " · "),
                                    sourceURL: source)
            }
            return EvidenceFact(level: .caution, title: title,
                                value: L10n.choose("No changes in 90 days", "Không sửa trong 90 ngày"),
                                detail: ["GitHub · " + L10n.choose("skill folder", "thư mục skill"), lastText].compactMap { $0 }.joined(separator: " · "),
                                sourceURL: source)
        }
        if m.status == "known", let last = m.lastCommit.flatMap(isoDay).map(displayDay) {
            // Đọc được lần sửa cuối nhưng chưa đếm xong 90 ngày: nói đúng phần đã biết.
            return EvidenceFact(level: .unknown, title: title,
                                value: L10n.choose("Last change \(last)", "Sửa lần cuối \(last)"),
                                detail: "GitHub · " + L10n.choose("skill folder · 90-day count not finished", "thư mục skill · chưa đếm xong 90 ngày"),
                                sourceURL: source)
        }
        switch m.reason {
        case "not a GitHub repository":
            return EvidenceFact(level: .unknown, title: title, value: L10n.choose("Unknown", "Không rõ"),
                                detail: L10n.choose("The skill is not in a GitHub repository", "Skill không nằm trong kho GitHub"))
        case "SKILL.md not found in the repository":
            return EvidenceFact(level: .unknown, title: title, value: L10n.choose("Unknown", "Không rõ"),
                                detail: L10n.choose("SkillRank could not find SKILL.md in the repository", "SkillRank không tìm thấy SKILL.md trong kho"))
        default:
            return EvidenceFact(level: .unknown, title: title, value: L10n.choose("Not checked yet", "Chưa kiểm"),
                                detail: L10n.choose("GitHub did not answer · next check at 7:00", "GitHub không trả lời · kiểm lại lúc 7:00"),
                                sourceURL: source)
        }
    }

    // MARK: Tương thích, Đã thử

    static func compatibility(_ skill: BoardSkill) -> EvidenceFact {
        let title = L10n.choose("Compatibility", "Tương thích")
        if let text = skill.skillFile?.compatibility?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            return EvidenceFact(level: .good, title: title, value: text,
                                detail: L10n.choose("As written in SKILL.md · not tested by SkillRank", "Theo SKILL.md · SkillRank chưa thử"),
                                sourceURL: skill.skillFileURL)
        }
        let detail = skill.skillFile == nil
            ? L10n.choose("SKILL.md has not been read yet", "Chưa đọc được SKILL.md")
            : L10n.choose("SKILL.md does not say which tools it supports", "SKILL.md không ghi skill chạy trên công cụ nào")
        return EvidenceFact(level: .unknown, title: title, value: L10n.choose("Unknown", "Không rõ"), detail: detail, sourceURL: skill.skillFileURL)
    }

    /// SkillRank chưa chạy thử skill nào: ô này luôn ghi đúng như vậy cho tới khi có phần thử thật.
    static func tested(_ skill: BoardSkill) -> EvidenceFact {
        EvidenceFact(level: .unknown, title: L10n.choose("Tested by SkillRank", "SkillRank đã thử"),
                     value: L10n.choose("Not tested yet", "Chưa thử"),
                     detail: L10n.choose("SkillRank has not run this skill", "SkillRank chưa chạy skill này"))
    }

    static func all(_ skill: BoardSkill) -> [EvidenceFact] {
        [safety(skill), maintenance(skill), compatibility(skill), tested(skill)]
    }

    // MARK: Dấu hiệu "skill đụng tới đâu"

    /// Thứ tự và tên của 6 loại dấu hiệu bộ gom kiểm (src/sources/signals.ts).
    static let signalKinds = ["terminal", "network", "secrets", "writes-outside", "obfuscated", "ignore-rules"]

    static func signalLabel(_ kind: String) -> String {
        switch kind {
        case "terminal": return L10n.choose("Runs terminal commands", "Chạy lệnh terminal")
        case "network": return L10n.choose("Sends data to the internet", "Gửi dữ liệu lên mạng")
        case "secrets": return L10n.choose("Reads keys or secret folders", "Đọc khóa hay thư mục bí mật")
        case "writes-outside": return L10n.choose("Writes files outside the project", "Ghi file ra ngoài dự án")
        case "obfuscated": return L10n.choose("Hidden or encoded code", "Có mã bị giấu hay mã hóa")
        case "ignore-rules": return L10n.choose("Asks the agent to ignore your rules", "Bảo agent bỏ qua quy tắc của bạn")
        default: return kind
        }
    }

    struct SignalLine: Equatable, Identifiable {
        let kind: String
        let label: String
        /// nil: chưa đọc được file; 0: đã đọc, không thấy.
        let count: Int?
        let firstHit: SignalHit?
        var id: String { kind }
    }

    static func signalLines(_ skill: BoardSkill) -> [SignalLine] {
        signalKinds.map { kind in
            guard let report = skill.signals, report.checked.contains(kind) else {
                return SignalLine(kind: kind, label: signalLabel(kind), count: nil, firstHit: nil)
            }
            return SignalLine(kind: kind, label: signalLabel(kind), count: report.counts[kind] ?? 0,
                              firstHit: report.hits.first { $0.kind == kind })
        }
    }

    // MARK: Lịch sử bản SKILL.md

    struct VersionLine: Equatable, Identifiable {
        let fingerprint: String
        let day: String
        let summary: String
        var id: String { fingerprint }
    }

    /// Mỗi bản một dòng, mới nhất trước. Bản cũ nhất là "bản đầu SkillRank lưu"; các bản sau ghi điều đổi đo được.
    static func versionLines(_ skill: BoardSkill) -> [VersionLine] {
        let list = skill.versions
        if list.isEmpty, let current = skill.skillMd {
            return [VersionLine(fingerprint: current.fingerprint, day: displayDay(current.firstSeen),
                                summary: L10n.choose("First version saved", "Bản đầu tiên được lưu"))]
        }
        return list.enumerated().map { index, version in
            let older = index + 1 < list.count ? list[index + 1] : nil
            guard let older else {
                return VersionLine(fingerprint: version.fingerprint, day: displayDay(version.firstSeen),
                                   summary: L10n.choose("First version saved", "Bản đầu tiên được lưu"))
            }
            return VersionLine(fingerprint: version.fingerprint, day: displayDay(version.firstSeen),
                               summary: changeSummary(from: older, to: version))
        }
    }

    /// Điều đổi đo được giữa hai bản: thêm lệnh terminal, thêm quyền công cụ. Không đo được thì chỉ nói "SKILL.md đổi".
    static func changeSummary(from old: SkillVersion, to new: SkillVersion) -> String {
        var parts: [String] = []
        let change = versionChange(from: old, to: new)
        if change.addedTerminalLines > 0 {
            let n = change.addedTerminalLines
            parts.append(L10n.choose("\(n) more terminal line\(n == 1 ? "" : "s")", "thêm \(n) dòng lệnh terminal"))
        }
        if !change.addedTools.isEmpty {
            parts.append(L10n.choose("new tool permissions: ", "xin thêm quyền: ") + change.addedTools.joined(separator: ", "))
        }
        let head = L10n.choose("SKILL.md changed", "SKILL.md thay đổi")
        return parts.isEmpty ? head : head + " · " + parts.joined(separator: " · ")
    }

    struct VersionChange: Equatable {
        let addedTerminalLines: Int
        let addedTools: [String]
        var addsRisk: Bool { addedTerminalLines > 0 || !addedTools.isEmpty }
    }

    static func versionChange(from old: SkillVersion, to new: SkillVersion) -> VersionChange {
        let before = old.signalCounts?["terminal"]
        let after = new.signalCounts?["terminal"]
        let added = (before != nil && after != nil) ? max(0, after! - before!) : 0
        var tools: [String] = []
        if let oldTools = old.allowedTools, let newTools = new.allowedTools {
            let known = Set(oldTools.map { $0.lowercased() })
            tools = newTools.filter { !known.contains($0.lowercased()) }
        }
        return VersionChange(addedTerminalLines: added, addedTools: tools)
    }

    /// Skill đã lưu có bản SKILL.md mới: bản mới nhất được thấy lần đầu sau ngày lưu, và không phải bản đầu tiên SkillRank ghi.
    static func hasNewVersion(savedAt: Date, skill: BoardSkill?) -> Bool {
        guard let skill, skill.versions.count > 1, let newest = skill.versions.first else { return false }
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh") ?? .gmt
        f.dateFormat = "yyyy-MM-dd"
        return newest.firstSeen > f.string(from: savedAt)
    }

    // MARK: Ngày

    static func isoDay(_ iso: String) -> String? {
        let day = String(iso.prefix(10))
        return day.count == 10 && day.split(separator: "-").count == 3 ? day : nil
    }

    /// "2026-09-03" → "3 Sep 2026" (tiếng Việt: "3/9/2026").
    static func displayDay(_ day: String) -> String {
        let parts = day.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return String(day) }
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        guard (1...12).contains(parts[1]) else { return String(day) }
        return L10n.choose("\(parts[2]) \(months[parts[1] - 1]) \(parts[0])", "\(parts[2])/\(parts[1])/\(parts[0])")
    }
}

// MARK: - Xếp hạng của tab Khám phá

enum ExploreSort: String, CaseIterable, Hashable {
    case hotToday, trending7, mostInstalled
}

enum ExploreRanking {
    /// Tổng lượt cài tăng của 7 ngày gần nhất, chỉ khi đủ cả 7 ngày có số theo ngày (gainBasis "installs").
    /// Thiếu một ngày thì nil, không cộng phần có được rồi gọi là 7 ngày.
    static func sevenDayGain(key: String, history: BoardHistory?) -> Double? {
        guard let history, history.days.count >= 7 else { return nil }
        let points = history.skills[key] ?? [:]
        var total = 0.0
        for day in history.days.suffix(7) {
            guard let p = points[day], let gain = p.gain, p.gainBasis == "installs" else { return nil }
            total += gain
        }
        return total
    }

    /// Số ngày có lượt cài theo ngày trong history.json (để nói thật còn thiếu mấy ngày).
    static func daysWithDailyInstalls(history: BoardHistory?) -> Int {
        guard let history else { return 0 }
        return history.days.filter { day in history.skills.values.contains { $0[day]?.gainBasis == "installs" && $0[day]?.gain != nil } }.count
    }

    static func sorted(_ skills: [BoardSkill], by sort: ExploreSort, history: BoardHistory?) -> [BoardSkill] {
        switch sort {
        case .hotToday:
            return skills.sorted { $0.rank < $1.rank }
        case .trending7:
            return skills.compactMap { s in sevenDayGain(key: s.key, history: history).map { (s, $0) } }
                .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0.rank < $1.0.rank }
                .map(\.0)
        case .mostInstalled:
            return skills.filter { $0.installs != nil }
                .sorted { ($0.installs ?? 0) != ($1.installs ?? 0) ? ($0.installs ?? 0) > ($1.installs ?? 0) : $0.rank < $1.rank }
        }
    }
}

// MARK: - Tìm theo việc

enum SkillSearch {
    /// Tìm theo việc: mọi từ gõ (bỏ từ nối ngắn) phải có trong tên, mô tả, kho hoặc lĩnh vực của skill.
    static func matches(_ skill: BoardSkill, query: String) -> Bool {
        let words = terms(query)
        guard !words.isEmpty else { return true }
        let haystack = [skill.name, skill.description ?? "", skill.repo ?? "", skill.fields.joined(separator: " ")]
            .joined(separator: " ").lowercased()
        return words.allSatisfy { haystack.contains($0) }
    }

    static func terms(_ query: String) -> [String] {
        let stop: Set<String> = ["a", "an", "the", "to", "for", "of", "and", "or", "in", "on", "with", "my", "i", "me", "cho", "và", "của"]
        return query.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "-" })
            .map(String.init)
            .filter { !$0.isEmpty && !stop.contains($0) }
    }
}
