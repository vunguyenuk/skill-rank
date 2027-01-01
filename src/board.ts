// Bước A3 · ráp lại: đọc mọi nguồn → gộp trùng → chấm điểm → hỏi PR cho các skill đầu → xếp lại → bảng của ngày.
import type { Fetcher, Mention, SourceId } from './types.ts';
import { collectAll, type CollectOptions } from './collect.ts';
import { mergeSkills } from './merge.ts';
import { rankSkills, type GainBasis, type Previous } from './score.ts';
import { readPrActivity } from './sources/prs.ts';
import type { Field } from './fields.ts';
import { readAudit, screen, type SafetyLabel, type SafetyStats, type SkillAudit } from './safety.ts';
import { readSkillSizes, type SkillFileFacts, type SkillSize } from './sources/skillsize.ts';
import { readRepoFacts, type RepoFacts } from './sources/repofacts.ts';
import { readTokenCounts, TOKEN_MODEL, type TokenCounts } from './sources/tokens.ts';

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

export interface BuildOptions extends CollectOptions { previous?: Previous; previousDays?: number; prTop?: number; size?: number; maxAudits?: number; measureSize?: boolean; anthropicKey?: string; previousSafety?: PreviousSafety; maxWatchAudits?: number }

export async function buildBoard(fetcher: Fetcher, o: BuildOptions): Promise<Board> {
  return (await buildDay(fetcher, o)).board;
}

/** Bảng của ngày kèm số liệu của mọi skill đã gộp (để mai tính mức tăng, kể cả skill hôm nay chưa lên bảng). */
export async function buildDay(fetcher: Fetcher, o: BuildOptions): Promise<{ board: Board; snapshot: Previous; safetyWatch: SafetyWatchEntry[] }> {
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
    : await readSkillSizes(fetcher, o.githubToken, ranked.map((s) => ({ key: s.key, repo: s.repo, slug: s.slug })));
  // Fork, giấy phép, commit cuối, người đóng góp cho thẻ Quick stats (sources/repofacts.ts).
  const repoFacts = o.measureSize === false ? new Map<string, RepoFacts>()
    : await readRepoFacts(fetcher, o.githubToken, ranked.map((s) => ({ key: s.key, repo: s.repo, path: sizes.get(s.key)?.path })));
  // Số token thật của SKILL.md (sources/tokens.ts); không có khóa thì để trống và ghi vào missing.
  const tokenInputs = o.measureSize === false ? [] : ranked.flatMap((s) => {
    const z = sizes.get(s.key);
    return z?.text !== undefined ? [{ key: s.key, name: z.frontName, description: z.description, text: z.text }] : [];
  });
  const tokens = o.measureSize === false ? { counts: new Map<string, TokenCounts>() } : await readTokenCounts(fetcher, o.anthropicKey, tokenInputs, startedAt + 280_000);
  if (tokens.error) missing.push({ source: 'anthropic-count-tokens', error: tokens.error });
  const snapshot: Previous = {};
  for (const s of merged) {
    if (s.installs === undefined && s.stars === undefined) continue;
    const e: Previous[string] = {};
    if (s.installs !== undefined) { e.installs = s.installs; e.installsAt = today; }
    if (s.stars !== undefined) { e.stars = s.stars; e.starsAt = today; e.starsFrom = s.starsFrom; }
    for (const k of [s.key, ...s.aliases]) snapshot[k] = e;
  }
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
    })),
    ...(tokens.counts.size > 0 ? { tokenModel: TOKEN_MODEL } : {}),
    missing,
    safety,
    safetyNotices,
  };
  return { board, snapshot, safetyWatch };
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

/** Phần "size" trên bảng giữ đúng 3 số như trước; mô tả đã nằm ở "description". */
function sizeOnly({ path, words, bytes }: SkillSize): SkillSize {
  return { path, words, bytes };
}
