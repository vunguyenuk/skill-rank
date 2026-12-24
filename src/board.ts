// Bước A3 · ráp lại: đọc mọi nguồn → gộp trùng → chấm điểm → hỏi PR cho các skill đầu → xếp lại → bảng của ngày.
import type { Fetcher, Mention, SourceId } from './types.ts';
import { collectAll, type CollectOptions } from './collect.ts';
import { mergeSkills } from './merge.ts';
import { rankSkills, type GainBasis, type Previous } from './score.ts';
import { readPrActivity } from './sources/prs.ts';
import type { Field } from './fields.ts';
import { screen, type SafetyLabel, type SafetyStats, type SkillAudit } from './safety.ts';
import { readSkillSizes, type SkillSize } from './sources/skillsize.ts';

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
  /** Lọc an toàn: bao nhiêu skill bị bỏ vì dấu hiệu bơm số, chưa được kiểm, hoặc không qua đủ 3 lần kiểm của skills.sh. */
  safety?: SafetyStats;
}

export const boardDate = (now: Date) => now.toLocaleDateString('en-CA', { timeZone: 'Asia/Ho_Chi_Minh' });

export interface BuildOptions extends CollectOptions { previous?: Previous; previousDays?: number; prTop?: number; size?: number; maxAudits?: number; measureSize?: boolean }

export async function buildBoard(fetcher: Fetcher, o: BuildOptions): Promise<Board> {
  return (await buildDay(fetcher, o)).board;
}

/** Bảng của ngày kèm số liệu của mọi skill đã gộp (để mai tính mức tăng, kể cả skill hôm nay chưa lên bảng). */
export async function buildDay(fetcher: Fetcher, o: BuildOptions): Promise<{ board: Board; snapshot: Previous }> {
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
  const { kept: ranked, stats: safety } = await screen(fetcher, o.vercelOidcToken, candidates, size, o.maxAudits);
  if (!o.vercelOidcToken) missing.push({ source: 'skills.sh-audit', error: 'missing Vercel OIDC token: no skill could be checked' });
  // Độ dài SKILL.md cho các skill lên bảng (sources/skillsize.ts).
  const sizes = o.measureSize === false ? new Map<string, SkillSize>()
    : await readSkillSizes(fetcher, o.githubToken, ranked.map((s) => ({ key: s.key, repo: s.repo, slug: s.slug })));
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
      rank: i + 1, key: s.key, aliases: s.aliases, name: s.name, repo: s.repo, url: s.url, description: s.description, fields: s.fields,
      gain: s.gain, gainBasis: s.gainBasis, installs: s.installs, stars: s.stars, prs7d: s.prs7d, prDays7d: s.prDays7d,
      discussion: s.discussion, mentions: s.mentions.slice(0, 3).map(({ source, url, title }) => ({ source, url, title })),
      mentionCount: s.mentions.length,
      sources: s.sources, score: Math.round(s.score * 1000) / 1000, rankChange: null, isNew: false, safety: s.safety,
      ...(s.audit ? { audit: s.audit } : {}),
      ...(sizes.has(s.key) ? { size: sizes.get(s.key) } : {}),
    })),
    missing,
    safety,
  };
  return { board, snapshot };
}
