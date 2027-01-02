// Bước A3 · điểm "đang lên" (Hot Score).
// hot-v2 (kế hoạch 01/01, Vu duyệt 02/01): chỉ còn lượt cài tăng trong ngày trên skills.sh, ln(1 + mức tăng).
// Bỏ khỏi công thức: thảo luận, số ngày có PR, số nơi liệt kê, và mức tăng sao của kho. Các số đó vẫn được ghi lại,
// chỉ không cộng vào điểm. Bảng ghi scoreFormula để điểm khác công thức không bị đem so với nhau.
import type { MergedSkill } from './merge.ts';
import type { SourceId } from './types.ts';
import { tagFields, type Field } from './fields.ts';

export const SCORE_FORMULA = 'hot-v2';
/** Công thức cũ hot-v1 (22/12 tới 01/01): ln(1+mức tăng) + 0.5·ln(1+thảo luận) + ngày có PR/7 + 0.25·(số nguồn − 1). */
export const WEIGHTS = { gain: 1 };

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
  // hot-v2: sao của kho không còn tính vào mức tăng.
  gain = Math.round(gain);
  const discussion = s.mentions.reduce((sum, m) => sum + 1 + m.points + 2 * m.comments, 0);
  const prs7d = pr?.prs7d ?? 0;
  const prDays7d = pr?.prDays7d ?? 0;
  const score = WEIGHTS.gain * Math.log1p(gain);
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
    // Bằng điểm thì xếp theo tên: sao của kho không dùng để xếp hạng (kế hoạch 01/01).
    .sort((a, b) => b.score - a.score || b.gain - a.gain || a.name.localeCompare(b.name) || a.key.localeCompare(b.key));
}

/** Số hôm qua của skill: theo khóa chính, không có thì theo khóa phụ. */
export function lookup(previous: Previous | undefined, s: Pick<MergedSkill, 'key' | 'aliases'>): Previous[string] | undefined {
  if (!previous) return undefined;
  return previous[s.key] ?? s.aliases.map((a) => previous[a]).find((v) => v !== undefined);
}
