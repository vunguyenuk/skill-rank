// Bước A3 · điểm "đang lên". Theo kế hoạch: mức tăng 24 giờ, cộng thảo luận, cộng độ đều của PR.
// Dùng log để một skill rất lớn không đè hết; các hệ số là mặc định ban đầu, chỉnh lại sau 30 ngày có số thật.
import type { MergedSkill } from './merge.ts';
import type { SourceId } from './types.ts';
import { tagFields, type Field } from './fields.ts';

export const WEIGHTS = { gain: 1, discussion: 0.5, prRegularity: 1, extraSource: 0.25 };

/** Số của skill trong bảng hôm qua, theo khóa gộp. Bước A4 lưu và đưa vào. */
/** Ngày của từng số (installsAt, starsAt) để tính đúng khi số được mang sang từ ngày trước. */
export type Previous = Record<string, { installs?: number; installsAt?: string; stars?: number; starsAt?: string; starsFrom?: SourceId }>;
export interface PrActivity { prs7d: number; prDays7d: number }
/** day: so với bảng hôm qua. none: chưa đủ số (chưa có số hôm qua), không đoán. */
export type GainBasis = 'day' | 'none';

export interface Scored { gain: number; gainBasis: GainBasis; discussion: number; prs7d: number; prDays7d: number; score: number }

const dayNumber = (d: string) => Date.parse(`${d}T00:00:00Z`) / 86_400_000;

/** today: ngày của bảng; days: số ngày tới bảng đem ra so, dùng khi số không ghi ngày. Lỡ ngày thì chia đều để vẫn là mức tăng một ngày. */
export function scoreSkill(s: MergedSkill, prev?: Previous[string], pr?: PrActivity, ctx: { today?: string; days?: number } = {}): Scored {
  const daysSince = (at?: string) => (at && ctx.today ? Math.max(1, dayNumber(ctx.today) - dayNumber(at)) : ctx.days ?? 1);
  let gain = 0;
  let gainBasis: GainBasis = 'none';
  // Chỉ một cách: tổng hôm nay trừ tổng hôm qua. Chưa có số hôm qua thì gain = 0, gainBasis = 'none' (không nhân số theo giờ lên).
  if (prev?.installs !== undefined && s.installs !== undefined) { gain += Math.max(0, s.installs - prev.installs) / daysSince(prev.installsAt); gainBasis = 'day'; }
  // Sao là của cả kho: chỉ tính khi kho có một skill, skill không có lượt cài riêng, và hai ngày lấy sao cùng một nguồn.
  const sameStarSource = prev?.starsFrom === undefined || prev.starsFrom === s.starsFrom;
  if (!s.repoShared && s.installs === undefined && sameStarSource && prev?.stars !== undefined && s.stars !== undefined) {
    gain += Math.max(0, s.stars - prev.stars) / daysSince(prev.starsAt); gainBasis = 'day';
  }
  gain = Math.round(gain);
  const discussion = s.mentions.reduce((sum, m) => sum + 1 + m.points + 2 * m.comments, 0);
  const prs7d = pr?.prs7d ?? 0;
  const prDays7d = pr?.prDays7d ?? 0;
  const score = WEIGHTS.gain * Math.log1p(gain) + WEIGHTS.discussion * Math.log1p(discussion)
    + WEIGHTS.prRegularity * (prDays7d / 7) + WEIGHTS.extraSource * Math.max(0, s.sources.length - 1);
  return { gain, gainBasis, discussion, prs7d, prDays7d, score };
}

export type Ranked = MergedSkill & Scored & { fields: Field[] };

/** Ngành theo từ khóa trong tên và mô tả; không có thì lấy ngành do nguồn ghi (ví dụ nhóm trên AI UX Playground). */
function fieldsOf(s: MergedSkill): Field[] {
  const own = tagFields(s.name, s.description);
  return own.length ? own : (s.sourceFields ?? []);
}

export function rankSkills(skills: MergedSkill[], o: { previous?: Previous; previousDays?: number; today?: string; prActivity?: Map<string, PrActivity> } = {}): Ranked[] {
  return skills
    .map((s) => ({ ...s, ...scoreSkill(s, lookup(o.previous, s), s.repo ? o.prActivity?.get(s.repo) : undefined, { today: o.today, days: o.previousDays }),
      fields: fieldsOf(s) }))
    .sort((a, b) => b.score - a.score || b.gain - a.gain || (b.stars ?? -1) - (a.stars ?? -1) || a.name.localeCompare(b.name));
}

/** Số hôm qua của skill: theo khóa chính, không có thì theo khóa phụ. */
export function lookup(previous: Previous | undefined, s: Pick<MergedSkill, 'key' | 'aliases'>): Previous[string] | undefined {
  if (!previous) return undefined;
  return previous[s.key] ?? s.aliases.map((a) => previous[a]).find((v) => v !== undefined);
}
