// Bước A3 · ráp lại: đọc mọi nguồn → gộp trùng → chấm điểm → hỏi PR cho các skill đầu → xếp lại → bảng của ngày.
import type { Fetcher, Mention, SourceId } from './types.ts';
import { collectAll, type CollectOptions } from './collect.ts';
import { mergeSkills } from './merge.ts';
import { lookup, rankSkills, SCORE_FORMULA, type GainBasis, type Previous } from './score.ts';
import { readPrActivity } from './sources/prs.ts';
import type { Field } from './fields.ts';
import { readAudit, REQUIRED_AUDITS, screen, type SafetyLabel, type SafetyStats, type SkillAudit } from './safety.ts';
import { readSkillSizes, type SkillFileFacts, type SkillSize } from './sources/skillsize.ts';
import { maintenanceOf, readRepoFacts, skillDir, type Maintenance, type RepoFacts } from './sources/repofacts.ts';
import { descriptionText, readTokenCounts, TOKEN_MODEL, type TokenCounts } from './sources/tokens.ts';
import type { SignalReport } from './sources/signals.ts';
import { knownVersion, recordVersions, type SkillVersion, type SkillVersions } from './versions.ts';

export interface BoardSkill {
  rank: number;
  key: string;
  aliases: string[];
  name: string;
  repo?: string;
  url: string;
  description?: string;
  fields: Field[];
  gain: number;
  gainBasis: GainBasis;
  installs?: number;
  stars?: number;
  prs7d: number;
  prDays7d: number;
  discussion: number;
  mentions: Pick<Mention, 'source' | 'url' | 'title'>[];
  /** Tổng số bài thảo luận đếm được (mentions chỉ giữ 3 bài đầu). App ghi "N posts" từ số này. */
  mentionCount?: number;
  sources: SourceId[];
  score: number;
  /** Hạng hôm qua trừ hạng hôm nay: dương là lên. null khi không có hạng hôm qua để so. */
  rankChange: number | null;
  /** checked: qua đủ 3 lần kiểm của skills.sh. unchecked: chưa được kiểm đủ, app ghi rõ "chưa kiểm an toàn". */
  safety: SafetyLabel;
  /** Kết quả từng bên kiểm của skills.sh, đúng giá trị API trả. Không có khi không hỏi được. */
  audit?: SkillAudit;
  /** Hôm qua chưa có trên bảng (không tính ngày đầu). */
  isNew: boolean;
  /** SKILL.md thật trong kho: số chữ và số byte. Không có khi không tìm ra file. */
  size?: SkillSize;
  /** Đọc từ chính SKILL.md và thư mục skill: compatibility, license, allowed-tools, số lệnh terminal, số file script. */
  skillFile?: SkillFileFacts;
  /** Số liệu GitHub cho thẻ Quick stats; phần nào không đọc được thì không có. */
  github?: RepoFacts;
  /** Token của tên + mô tả ở đầu SKILL.md (phần nạp vào mọi cuộc trò chuyện), đếm bằng Anthropic count_tokens. */
  descriptionTokens?: number;
  /** Token của cả SKILL.md (phần nạp khi dùng skill), đếm bằng Anthropic count_tokens. */
  skillMdTokens?: number;
  // Các trường dưới đây luôn có trên bảng từ hot-v2 (02/01); bảng cũ đã lưu trước đó không có.
  /** Mã skill ổn định: kho + đường dẫn thư mục + tên ("owner/repo:skills/pdf:pdf"). Đường dẫn chưa biết thì ghi "?". */
  skillId?: string;
  /** Thư mục chứa SKILL.md trong kho ("" là gốc kho); không có khi chưa tìm ra file. */
  skillPath?: string;
  /** Ngày của số lượt cài (giờ Việt Nam). Khác ngày của bảng khi skills.sh lỗi hôm nay và số được giữ từ hôm trước. */
  installsAt?: string;
  /** Sao của cả kho GitHub. Chỉ để hiện; không dùng xếp hạng. */
  repo_stars?: number;
  /** Ngày đọc repo_stars (giờ Việt Nam); khác ngày của bảng khi là số giữ từ hôm trước. */
  repo_stars_at?: string;
  /** Duy trì theo riêng thư mục skill: commit cuối, số commit 90 ngày, link lịch sử commit. */
  maintenance?: Maintenance;
  /** Phiên bản SKILL.md đang thấy: dấu vân tay, ngày thấy lần đầu, link file. */
  skillMd?: { fingerprint: string; firstSeen: string; path: string; sourceUrl: string };
  /** Dấu hiệu "skill đụng tới đâu" kèm dòng trích (sources/signals.ts). Không phải kết luận. */
  signals?: SignalReport;
  /** Kết quả riêng của từng dịch vụ quét, như skills.sh hiện. Không bao giờ gộp thành "an toàn". */
  scans?: SkillScans;
  /** Các bản SKILL.md đã thấy của skill này, mới nhất trước, tối đa VERSIONS_ON_BOARD (lấy từ sổ history/skill-versions.json). */
  versions?: SkillVersion[];
}

/** Số bản SKILL.md gắn kèm mỗi skill trên bảng, để app hiện lịch sử và báo bản mới mà không tải thêm file. */
export const VERSIONS_ON_BOARD = 10;

/** Kết quả quét của từng dịch vụ trên skills.sh cho một skill. */
export interface SkillScans {
  /** audited: có ít nhất một dịch vụ quét. not-audited: skills.sh chưa có lần quét nào. unknown: không hỏi được. */
  state: 'audited' | 'not-audited' | 'unknown';
  reason?: string;
  /** Kết quả của các dịch vụ đang hiện trên trang skill của skills.sh (SHOWN_SCANNERS). */
  results: ScanResult[];
  /** API của skills.sh còn trả kết quả của dịch vụ mà trang không hiện nữa (đối chiếu 02/01/2027: Runlayer, ZeroLeaks,
   *  ngày quét từ 02–04/2026). Giữ lại kèm ngày để truy được, nhưng không phải kết quả đang hiện. */
  notShownOnPage?: ScanResult[];
  /** Trang skill trên skills.sh, nơi hiện các kết quả này. */
  sourceUrl?: string;
  /** Giờ hỏi skills.sh. */
  checkedAt?: string;
}

export interface ScanResult { provider: string; status: string; riskLevel?: string; auditedAt?: string; summary?: string }

/** Dịch vụ quét đang hiện trên trang skill của skills.sh (đối chiếu trang frontend-design và grill-me ngày 02/01/2027). */
export const SHOWN_SCANNERS = REQUIRED_AUDITS;

/** Skill nằm trong top lâu năm của skills.sh (theo tổng lượt cài) mà không lên bảng hôm nay, kèm lý do. */
export interface CoverageEntry {
  skillsShId: string;
  key: string;
  name: string;
  repo?: string;
  installs: number;
  /** Hạng theo tổng lượt cài trong danh sách All Time của skills.sh hôm nay. */
  allTimeRank: number;
  /** Vì sao không có trên bảng: ranked-below (dưới hạng 50 theo Hot Score), scan-flagged (có dịch vụ ghi warn/fail),
   *  install-pattern (dấu hiệu bơm số). */
  reason: 'ranked-below' | 'scan-flagged' | 'install-pattern';
  hotRank?: number;
  score?: number;
  scans: SkillScans;
  sourceUrl: string;
}

/** Cảnh báo đã quan sát thật, tách khỏi bảng xếp hạng. observedAt là thời điểm hỏi nguồn, không phải thời điểm audit. */
export interface SafetyNotice {
  key: string;
  name: string;
  skillsShId: string;
  observedAt: string;
  audit: SkillAudit;
}

/** Danh sách nội bộ của các skill từng lên bảng; không chứa dữ liệu Saved của người dùng. */
export interface SafetyWatchEntry {
  key: string;
  name: string;
  skillsShId: string;
  lastListed: string;
  lastAttemptedAt?: string;
}

export interface PreviousSafety {
  notices?: SafetyNotice[];
  watch?: SafetyWatchEntry[];
  listedKeys?: string[];
}

export interface Board {
  /** Ngày của bảng theo giờ Việt Nam. */
  date: string;
  generatedAt: string;
  /** Chưa có bảng hôm qua: mức tăng chỉ là mức đổi theo giờ. */
  firstDay: boolean;
  /** Ngày của bảng đem ra so (thường là hôm qua), null nếu không có. */
  comparedTo: string | null;
  /** 50 skill đầu; app hiện 10 skill đầu của All hoặc của ngành đã chọn. */
  skills: BoardSkill[];
  missing: { source: string; error: string }[];
  /** Mô hình đã dùng để đếm descriptionTokens/skillMdTokens; không có khi không đếm được skill nào. */
  tokenModel?: string;
  /** Phiên bản công thức Hot Score (score.ts). */
  scoreFormula?: string;
  /** Top lâu năm của skills.sh không có trên bảng hôm nay, kèm lý do và kết quả quét (kế hoạch 01/01, mục độ phủ). */
  coverage?: CoverageEntry[];
  /** Lọc an toàn: bao nhiêu skill bị bỏ vì dấu hiệu bơm số, chưa được kiểm, hoặc không qua đủ 3 lần kiểm của skills.sh. */
  safety?: SafetyStats;
  /** Cảnh báo từ nguồn kiểm thật, kể cả skill không còn trong Top 50. Không đồng nghĩa kiểm tra liên tục. */
  safetyNotices?: SafetyNotice[];
}

export const boardDate = (now: Date) => now.toLocaleDateString('en-CA', { timeZone: 'Asia/Ho_Chi_Minh' });

const SAFETY_WINDOW_DAYS = 30;
const WATCH_AUDITS_PER_RUN = 12;
const withinSafetyWindow = (at: string, now: Date) => {
  const age = now.getTime() - Date.parse(at);
  return Number.isFinite(age) && age >= 0 && age < SAFETY_WINDOW_DAYS * 86_400_000;
};

export interface BuildOptions extends CollectOptions { previous?: Previous; previousDays?: number; prTop?: number; size?: number; maxAudits?: number; measureSize?: boolean; anthropicKey?: string; previousBoard?: Board; previousVersions?: SkillVersions; coverageTop?: number; previousSafety?: PreviousSafety; maxWatchAudits?: number }

export async function buildBoard(fetcher: Fetcher, o: BuildOptions): Promise<Board> {
  return (await buildDay(fetcher, o)).board;
}

/** Bảng của ngày kèm số liệu của mọi skill đã gộp (để mai tính mức tăng, kể cả skill hôm nay chưa lên bảng). */
export async function buildDay(fetcher: Fetcher, o: BuildOptions): Promise<{ board: Board; snapshot: Previous; safetyWatch: SafetyWatchEntry[]; versions: SkillVersions }> {
  const startedAt = Date.now();
  const { results, missing } = await collectAll(fetcher, o);
  const merged = mergeSkills(results);
  const prTop = o.prTop ?? 30;
  const size = o.size ?? 50;
  const today = boardDate(o.now);
  // Không hỏi PR cho skill có dấu hiệu bơm số (sources/skillssh.ts), cho đỡ tốn lượt.
  const eligible = (s: { burst: boolean; cluster: boolean; webSource: boolean }) => !s.burst && !s.cluster && !s.webSource;
  const first = rankSkills(merged, { previous: o.previous, previousDays: o.previousDays, today }).filter(eligible);
  const repos = [...new Set(first.slice(0, prTop).map((s) => s.repo).filter((r): r is string => !!r))];
  const prActivity = prTop > 0 ? await readPrActivity(fetcher, o.githubToken, repos, o.now) : new Map();
  // Skill mới, chưa có lượt cài hay số nào, vẫn được xét như thường (Vu, 22/12): chưa đủ số thì mức tăng để trống.
  const candidates = rankSkills(merged, { previous: o.previous, previousDays: o.previousDays, today, prActivity });
  // Lọc an toàn (safety.ts).
  const observedAt = o.now.toISOString();
  const maxAudits = o.maxAudits ?? 150;
  const notices = new Map((o.previousSafety?.notices ?? [])
    .filter((n) => withinSafetyWindow(n.observedAt, o.now)).map((n) => [n.key, n]));
  const knownFlags = new Set([...notices.values()].flatMap((n) => [n.key, n.skillsShId]));
  const { kept, stats: safety, observations } = await screen(fetcher, o.vercelOidcToken, candidates, size, maxAudits, knownFlags);

  // Theo dõi thêm các skill từng lên bảng 30 ngày gần đây, luân phiên theo lần hỏi cũ nhất.
  // Không gửi danh sách Saved lên server. Dùng cùng ngân sách audit, tối đa 12 lượt bổ sung mỗi lần chạy.
  const watch = new Map((o.previousSafety?.watch ?? [])
    .filter((w) => withinSafetyWindow(w.lastListed, o.now)).map((w) => [w.key, w]));
  const remember = (s: { key: string; name: string; skillsShId?: string }, lastListed: string) => {
    if (!s.skillsShId) return;
    const old = watch.get(s.key);
    watch.set(s.key, { key: s.key, name: s.name, skillsShId: s.skillsShId, lastListed,
      ...(old?.skillsShId === s.skillsShId ? { lastAttemptedAt: old.lastAttemptedAt } : {}) });
  };
  // Hỗ trợ migration: khôi phục ID chính xác từ nguồn thu thập cho khóa của bảng cũ, không đoán ID từ tên.
  const listed = new Set(o.previousSafety?.listedKeys ?? []);
  for (const s of candidates) if (listed.has(s.key) && !watch.has(s.key)) remember(s, observedAt);
  for (const s of kept) remember(s, observedAt);
  // Giữ cả các cảnh báo chưa được gỡ trong danh sách kiểm lại (khi vẫn trong cửa sổ 30 ngày).
  for (const n of notices.values()) if (!watch.has(n.key)) remember(n, n.observedAt);
  if (o.vercelOidcToken && safety.auditErrors === 0) {
    const todo = [...watch.values()].sort((a, b) => (a.lastAttemptedAt ?? '').localeCompare(b.lastAttemptedAt ?? '') || a.key.localeCompare(b.key));
    const ids = [...new Set(todo.map((w) => w.skillsShId).filter((id) => !observations.has(id)))]
      .slice(0, Math.max(0, Math.min(o.maxWatchAudits ?? WATCH_AUDITS_PER_RUN, maxAudits - observations.size)));
    // Nhóm nhỏ để không tăng không giới hạn số lượt gọi song song.
    for (let i = 0; i < ids.length && Date.now() - startedAt < 200_000; i += 4) {
      const group = ids.slice(i, i + 4);
      const results = await Promise.all(group.map((id) => readAudit(fetcher, o.vercelOidcToken!, id)));
      group.forEach((id, j) => observations.set(id, results[j]));
    }
  }
  for (const w of watch.values()) if (observations.has(w.skillsShId)) w.lastAttemptedAt = observedAt;
  // Chỉ gỡ cảnh báo khi có đủ 3 pass thật. Mất mạng/404/partial không thể chứng minh an toàn.
  for (const [key, n] of notices) if (observations.get(n.skillsShId)?.verdict === 'pass') notices.delete(key);
  for (const s of [...candidates, ...watch.values()]) {
    const result = s.skillsShId ? observations.get(s.skillsShId) : undefined;
    if (s.skillsShId && result?.verdict === 'flagged' && result.audit) {
      notices.set(s.key, { key: s.key, name: s.name, skillsShId: s.skillsShId, observedAt, audit: result.audit });
    }
  }
  // Một skill có thể mất ID nguồn trong lần thu thập này, nhưng vẫn được recheck qua watchlist.
  // Không để cảnh báo mới và một mục được đề nghị xuất hiện đồng thời.
  const blockedIds = new Set([...notices.values()].map((n) => n.skillsShId));
  const ranked = kept.filter((s) => {
    if (!notices.has(s.key) && (!s.skillsShId || !blockedIds.has(s.skillsShId))) return true;
    safety.droppedFlagged++;
    if (s.safety === 'checked') safety.keptChecked--; else safety.keptUnchecked--;
    return false;
  });
  const safetyWatch = [...watch.values()];
  const safetyNotices = [...notices.values()].sort((a, b) => b.observedAt.localeCompare(a.observedAt) || a.key.localeCompare(b.key));
  if (!o.vercelOidcToken) missing.push({ source: 'skills.sh-audit', error: 'missing Vercel OIDC token: no skill could be checked' });
  // Độ dài SKILL.md cho các skill lên bảng (sources/skillsize.ts).
  const sizes = o.measureSize === false ? new Map<string, SkillSize>()
    : await readSkillSizes(fetcher, o.githubToken, ranked.map((s) => ({ key: s.key, repo: s.repo, slug: s.slug })), startedAt + 180_000);
  // Fork, giấy phép, commit cuối, người đóng góp cho thẻ Quick stats (sources/repofacts.ts).
  const repoFacts = o.measureSize === false ? new Map<string, RepoFacts>()
    : await readRepoFacts(fetcher, o.githubToken, ranked.map((s) => ({ key: s.key, repo: s.repo, path: sizes.get(s.key)?.path })), 4, o.now);
  // Số token thật của SKILL.md (sources/tokens.ts); không có khóa thì để trống và ghi vào missing.
  // Bản SKILL.md đã đếm token trước đây (cùng dấu vân tay, cùng mô hình) thì dùng lại số cũ, không gọi lại.
  const previousVersions = o.previousVersions ?? {};
  const idOf = (s: { key: string; repo?: string; slug: string }) => skillIdOf(s.repo, sizes.get(s.key)?.path, s.slug);
  const reused = new Map<string, TokenCounts>();
  const tokenInputs = o.measureSize === false ? [] : ranked.flatMap((s) => {
    const z = sizes.get(s.key);
    if (z?.text === undefined || !z.fingerprint) return [];
    const old = knownVersion(previousVersions, idOf(s), z.fingerprint);
    // Chỉ dùng lại khi bản cũ có đủ số: thiếu số phần mô tả (lần trước đếm lỗi) thì đếm lại.
    const needsDescription = descriptionText(z.frontName, z.description) !== undefined;
    if (old?.skillMdTokens !== undefined && old.tokenModel === TOKEN_MODEL && (!needsDescription || old.descriptionTokens !== undefined)) {
      reused.set(s.key, { skillMdTokens: old.skillMdTokens, ...(old.descriptionTokens !== undefined ? { descriptionTokens: old.descriptionTokens } : {}) });
      return [];
    }
    return [{ key: s.key, name: z.frontName, description: z.description, text: z.text }];
  });
  const counted = o.measureSize === false ? { counts: new Map<string, TokenCounts>() }
    : tokenInputs.length === 0 ? { counts: new Map<string, TokenCounts>() }
    : await readTokenCounts(fetcher, o.anthropicKey, tokenInputs, startedAt + 240_000);
  if (counted.error) missing.push({ source: 'anthropic-count-tokens', error: counted.error });
  const tokens = { counts: new Map([...reused, ...counted.counts]) };
  // Phiên bản SKILL.md: lưu thêm khi dấu vân tay mới, không sửa dòng cũ (versions.ts).
  const recorded = recordVersions(previousVersions, ranked.flatMap((s) => {
    const z = sizes.get(s.key);
    if (!z?.fingerprint) return [];
    const t = tokens.counts.get(s.key);
    return [{ skillId: idOf(s), fingerprint: z.fingerprint, path: z.path,
      ...(t ? { skillMdTokens: t.skillMdTokens, ...(t.descriptionTokens !== undefined ? { descriptionTokens: t.descriptionTokens } : {}), tokenModel: TOKEN_MODEL } : {}),
      ...(z.signals ? { signalCounts: z.signals.counts } : {}),
      ...(z.file ? { allowedTools: z.file.allowedTools } : {}) }];
  }), today);

  // Số của hôm trước cho phần hôm nay đọc lỗi (kế hoạch 01/01): giữ số cũ, ghi đúng ngày của số đó.
  const prevSkills = new Map<string, BoardSkill>();
  for (const p of o.previousBoard?.skills ?? []) for (const k of [p.key, ...(p.aliases ?? [])]) if (!prevSkills.has(k)) prevSkills.set(k, p);
  const prevOf = (s: { key: string; aliases: string[] }) => [s.key, ...s.aliases].map((k) => prevSkills.get(k)).find((v) => v !== undefined);
  const scansOf = (skillsShId: string | undefined, previous?: SkillScans): SkillScans => {
    if (!skillsShId) return { state: 'unknown', reason: 'not listed on skills.sh', results: [] };
    const sourceUrl = `https://skills.sh/${skillsShId}`;
    if (!o.vercelOidcToken) return previous ?? { state: 'unknown', reason: 'missing Vercel OIDC token', results: [], sourceUrl };
    const ob = observations.get(skillsShId);
    if (!ob || ob.verdict === 'error' || !ob.audit) {
      if (previous && previous.state !== 'unknown') return previous;
      return { state: 'unknown', reason: ob ? 'skills.sh audit page could not be read' : 'not checked in this run', results: [], sourceUrl };
    }
    const all: ScanResult[] = ob.audit.results.map(({ provider, status, riskLevel, auditedAt, summary }) =>
      ({ provider, status, ...(riskLevel ? { riskLevel } : {}), ...(auditedAt ? { auditedAt } : {}), ...(summary ? { summary } : {}) }));
    const shown = (r: ScanResult) => SHOWN_SCANNERS.some((x) => x.match.test(r.provider));
    const results = all.filter(shown);
    const hidden = all.filter((r) => !shown(r));
    return { state: results.length ? 'audited' : 'not-audited', results, ...(hidden.length ? { notShownOnPage: hidden } : {}),
      sourceUrl, checkedAt: observedAt };
  };
  const newFields = (s: (typeof ranked)[number]) => {
    const z = sizes.get(s.key);
    const f = repoFacts.get(s.key);
    const prev = prevOf(s);
    const out: Partial<BoardSkill> & Required<Pick<BoardSkill, 'skillId' | 'maintenance' | 'scans'>> = {
      skillId: idOf(s),
      maintenance: maintenanceOf(s.repo, z?.path, f, observedAt),
      scans: scansOf(s.skillsShId, prev?.scans),
    };
    if (z) out.skillPath = skillDir(z.path);
    if (s.installs !== undefined) out.installsAt = today;
    else {
      const p = lookup(o.previous, s);
      if (p?.installs !== undefined && p.installsAt) { out.installs = p.installs; out.installsAt = p.installsAt; }
    }
    if (f?.repoStars !== undefined) { out.repo_stars = f.repoStars; out.repo_stars_at = today; }
    else if (prev?.repo_stars !== undefined && prev.repo_stars_at) { out.repo_stars = prev.repo_stars; out.repo_stars_at = prev.repo_stars_at; }
    if (out.maintenance.status === 'unknown' && out.maintenance.reason === 'GitHub commit history could not be read'
      && prev?.maintenance?.status === 'known' && prev.maintenance.path === out.maintenance.path) out.maintenance = prev.maintenance;
    if (z?.fingerprint && s.repo) {
      out.skillMd = { fingerprint: z.fingerprint, firstSeen: recorded.firstSeen.get(out.skillId) ?? today, path: z.path,
        sourceUrl: `https://github.com/${s.repo}/blob/HEAD/${z.path.split('/').map(encodeURIComponent).join('/')}` };
    }
    if (z?.signals) out.signals = z.signals;
    return out;
  };

  // Độ phủ: top lâu năm của skills.sh (theo tổng lượt cài) mà không lên bảng hôm nay, kèm lý do và kết quả quét.
  const onBoard = new Set(ranked.map((s) => s.key));
  const allTime = merged.filter((s) => s.skillsShId && s.installs !== undefined && s.sources.includes('skills.sh'))
    .sort((a, b) => b.installs! - a.installs! || a.key.localeCompare(b.key))
    .slice(0, o.coverageTop ?? 30);
  const hotIndex = new Map(candidates.map((s, i) => [s.key, i]));
  // Dùng chung ngân sách hỏi trang quét (maxAudits) với phần lọc an toàn và danh sách kiểm lại.
  const coverageTodo = allTime.filter((s) => !onBoard.has(s.key) && !observations.has(s.skillsShId!))
    .slice(0, Math.max(0, maxAudits - observations.size));
  if (o.vercelOidcToken) {
    for (let i = 0; i < coverageTodo.length && Date.now() - startedAt < 200_000; i += 4) {
      const group = coverageTodo.slice(i, i + 4);
      const results = await Promise.all(group.map((x) => readAudit(fetcher, o.vercelOidcToken!, x.skillsShId!)));
      group.forEach((x, j) => observations.set(x.skillsShId!, results[j]));
    }
  }
  const coverage: CoverageEntry[] = allTime.flatMap((s, i) => {
    if (onBoard.has(s.key)) return [];
    const verdict = observations.get(s.skillsShId!)?.verdict;
    const flagged = verdict === 'flagged' || notices.has(s.key) || blockedIds.has(s.skillsShId!);
    // Giống screen(): không đủ pass mà có dấu hiệu bơm số, hoặc đủ pass mà vừa burst vừa cluster, đều bị bỏ vì dấu hiệu bơm số.
    const pattern = (verdict !== 'pass' && (s.burst || s.cluster || s.webSource)) || (verdict === 'pass' && s.burst && s.cluster);
    const idx = hotIndex.get(s.key);
    const c = candidates[idx ?? -1];
    return [{ skillsShId: s.skillsShId!, key: s.key, name: s.name, ...(s.repo ? { repo: s.repo } : {}), installs: s.installs!, allTimeRank: i + 1,
      reason: flagged ? 'scan-flagged' : pattern ? 'install-pattern' : 'ranked-below',
      ...(idx !== undefined ? { hotRank: idx + 1, score: Math.round(c.score * 1000) / 1000 } : {}),
      scans: scansOf(s.skillsShId), sourceUrl: `https://skills.sh/${s.skillsShId}` } satisfies CoverageEntry];
  });

  const snapshot: Previous = {};
  for (const s of merged) {
    if (s.installs === undefined && s.stars === undefined) continue;
    const e: Previous[string] = {};
    if (s.installs !== undefined) { e.installs = s.installs; e.installsAt = today; }
    if (s.stars !== undefined) { e.stars = s.stars; e.starsAt = today; e.starsFrom = s.starsFrom; }
    for (const k of [s.key, ...s.aliases]) snapshot[k] = e;
  }
  const versionsOf = (s: (typeof ranked)[number]): { versions?: SkillVersion[] } => {
    const list = recorded.versions[idOf(s)];
    return list && list.length > 0 ? { versions: [...list].reverse().slice(0, VERSIONS_ON_BOARD) } : {};
  };
  const board: Board = {
    date: today,
    generatedAt: o.now.toISOString(),
    firstDay: !o.previous || Object.keys(o.previous).length === 0,
    comparedTo: null,
    skills: ranked.map((s, i) => ({
      rank: i + 1, key: s.key, aliases: s.aliases, name: s.name, repo: s.repo, url: s.url, description: skillDescription(sizes.get(s.key)), fields: s.fields,
      gain: s.gain, gainBasis: s.gainBasis, installs: s.installs, stars: s.stars, prs7d: s.prs7d, prDays7d: s.prDays7d,
      discussion: s.discussion, mentions: s.mentions.slice(0, 3).map(({ source, url, title }) => ({ source, url, title })),
      mentionCount: s.mentions.length,
      sources: s.sources, score: Math.round(s.score * 1000) / 1000, rankChange: null, isNew: false, safety: s.safety,
      ...(s.audit ? { audit: s.audit } : {}),
      ...(sizes.has(s.key) ? { size: sizeOnly(sizes.get(s.key)!) } : {}),
      ...(sizes.get(s.key)?.file ? { skillFile: sizes.get(s.key)!.file } : {}),
      ...(repoFacts.has(s.key) ? { github: repoFacts.get(s.key) } : {}),
      ...tokenFields(tokens.counts.get(s.key)),
      ...newFields(s),
      ...versionsOf(s),
    })),
    ...(tokens.counts.size > 0 ? { tokenModel: TOKEN_MODEL } : {}),
    scoreFormula: SCORE_FORMULA,
    ...(coverage.length > 0 ? { coverage } : {}),
    missing,
    safety,
    safetyNotices,
  };
  return { board, snapshot, safetyWatch, versions: recorded.versions };
}

/**
 * Mô tả trên bảng chỉ lấy từ SKILL.md của chính skill (29/12: nhiều nguồn trả mô tả của cả kho,
 * ví dụ "Open-source AI video editor" cho skill figma). Không đọc được SKILL.md thì để trống, không lấy mô tả kho.
 */
function skillDescription(size: SkillSize | undefined): string | undefined {
  return size?.description;
}

function tokenFields(t: TokenCounts | undefined): { descriptionTokens?: number; skillMdTokens?: number } {
  if (!t) return {};
  return { ...(t.descriptionTokens !== undefined ? { descriptionTokens: t.descriptionTokens } : {}), skillMdTokens: t.skillMdTokens };
}

/** Mã skill ổn định: kho + đường dẫn thư mục chứa SKILL.md + tên (kế hoạch 01/01), để hai skill trùng tên không bị gộp.
 *  Không có kho GitHub thì "~"; chưa tìm ra SKILL.md thì đường dẫn là "?". */
export function skillIdOf(repo: string | undefined, skillMdPath: string | undefined, slug: string): string {
  return `${repo ?? '~'}:${skillMdPath === undefined ? '?' : skillDir(skillMdPath)}:${slug}`;
}

/** Phần "size" trên bảng giữ đúng 3 số như trước; mô tả đã nằm ở "description". */
function sizeOnly({ path, words, bytes }: SkillSize): SkillSize {
  return { path, words, bytes };
}
