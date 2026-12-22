// Bước A3 · ráp lại: đọc mọi nguồn → gộp trùng → chấm điểm → hỏi PR cho các skill đầu → xếp lại → bảng của ngày.
import type { Fetcher, Mention, SourceId } from './types.ts';
import { collectAll, type CollectOptions } from './collect.ts';
import { mergeSkills } from './merge.ts';
import { rankSkills, type GainBasis, type Previous } from './score.ts';
import { readPrActivity } from './sources/prs.ts';
import type { Field } from './fields.ts';
import { screen, type SafetyStats } from './safety.ts';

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
  sources: SourceId[];
  score: number;
  /** Hạng hôm qua trừ hạng hôm nay: dương là lên. null khi không có hạng hôm qua để so. */
  rankChange: number | null;
  /** Hôm qua chưa có trên bảng (không tính ngày đầu). */
  isNew: boolean;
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

export interface BuildOptions extends CollectOptions { previous?: Previous; previousDays?: number; prTop?: number; size?: number; maxAudits?: number }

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
  // Skill có dấu hiệu bơm số hoặc không có trên skills.sh (không có trang kiểm an toàn) thì không hỏi PR cho tốn lượt.
  const eligible = (s: { suspect: boolean; skillsShId?: string }) => !s.suspect && !!s.skillsShId;
  const first = rankSkills(merged, { previous: o.previous, previousDays: o.previousDays, today }).filter(eligible);
  const repos = [...new Set(first.slice(0, prTop).map((s) => s.repo).filter((r): r is string => !!r))];
  const prActivity = prTop > 0 ? await readPrActivity(fetcher, o.githubToken, repos, o.now) : new Map();
  // Skill chỉ có tên trong một danh sách, không có số nào để xếp, thì không lên bảng.
  const candidates = rankSkills(merged, { previous: o.previous, previousDays: o.previousDays, today, prActivity })
    .filter((s) => s.score > 0 || s.stars !== undefined || s.installs !== undefined);
  // Lọc an toàn: chỉ giữ skill qua đủ 3 lần kiểm của skills.sh (safety.ts).
  const { kept: ranked, stats: safety } = await screen(fetcher, o.vercelOidcToken, candidates, size, o.maxAudits);
  if (!o.vercelOidcToken) missing.push({ source: 'skills.sh-audit', error: 'missing Vercel OIDC token: no skill can pass the safety check' });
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
      sources: s.sources, score: Math.round(s.score * 1000) / 1000, rankChange: null, isNew: false,
    })),
    missing,
    safety,
  };
  return { board, snapshot };
}
