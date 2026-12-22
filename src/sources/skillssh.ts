// skills.sh. API: https://skills.sh/api/v1/skills, cần mã Vercel OIDC (chỉ có khi chạy trên Vercel).
// Theo tài liệu skills.sh/docs/api và trang skills.sh/hot (đọc 22/12/2026):
// - view=hot: "installs" ở bảng này là lượt cài TRONG GIỜ VỪA QUA (trang ghi cột "1H / Change", ví dụ 601+601),
//   installsYesterday = cùng giờ hôm qua, change = giờ này trừ hôm qua. Không phải tổng.
// - view=all-time: "installs" = tổng lượt cài đã bỏ trùng. Lọc theo kho bằng source=owner/repo.
// Nên: bảng Hot chỉ dùng để tìm skill; tổng lượt cài lấy ở All Time. Mức tăng 24 giờ = tổng hôm nay trừ tổng hôm qua (score.ts).
// Dòng có lượt cài trong giờ bằng (hoặc hơn) tổng, tức hôm qua chưa có lượt nào, bị đánh dấu nghi ngờ:
// đây là dấu hiệu của đợt skill độc LeaderboardCoup (JFrog, 21/12/2026). Không tìm được tổng cũng bị đánh dấu.
import type { Fetcher, RawSkill, SourceResult } from '../types.ts';
import { getJson, num, repoFromUrl, safely } from '../util.ts';

export const SKILLS_SH_API = 'https://skills.sh/api/v1/skills';

interface Item { id?: string; slug?: string; name?: string; skill?: string; source?: string; description?: string;
  installs?: number; installsYesterday?: number; change?: number; url?: string; installUrl?: string | null; isDuplicate?: boolean }
type Page = { data?: Item[]; skills?: Item[]; items?: Item[] };

const items = (b: Page) => b.data ?? b.skills ?? b.items ?? [];
const slugOfItem = (it: Item) => it.slug ?? it.name ?? it.skill ?? '';
const isRepo = (s?: string) => !!s && /^[^/\s]+\/[^/\s]+$/.test(s);
/** Mã của skill trên skills.sh, dạng "{source}/{slug}", dùng cho trang chi tiết và trang kiểm an toàn. */
export const idOf = (it: Item) => it.id ?? (it.source && slugOfItem(it) ? `${it.source}/${slugOfItem(it)}` : undefined);

export interface SkillsShOptions { hotLimit?: number; topLimit?: number; maxSources?: number }

export function readSkillsSh(fetcher: Fetcher, oidcToken: string | undefined, o: SkillsShOptions = {}): Promise<SourceResult> {
  return safely('skills.sh', async () => {
    if (!oidcToken) throw new Error('missing Vercel OIDC token');
    const auth = { authorization: `Bearer ${oidcToken}` };
    const hot = items(await getJson<Page>(fetcher, `${SKILLS_SH_API}?view=hot&per_page=${o.hotLimit ?? 100}`, auth)).filter((it) => !it.isDuplicate);
    const top = items(await getJson<Page>(fetcher, `${SKILLS_SH_API}?view=all-time&per_page=${o.topLimit ?? 200}`, auth)).filter((it) => !it.isDuplicate);

    // Tổng lượt cài theo mã skill, từ All Time.
    const totals = new Map<string, number>();
    const keep = (it: Item) => { const id = idOf(it); const n = num(it.installs); if (id && n !== undefined) totals.set(id, n); };
    top.forEach(keep);
    const sources = [...new Set(hot.filter((it) => !totals.has(idOf(it) ?? '')).map((it) => it.source).filter(isRepo))] as string[];
    for (const src of sources.slice(0, o.maxSources ?? 60)) {
      try {
        const list = items(await getJson<Page>(fetcher, `${SKILLS_SH_API}?view=all-time&source=${encodeURIComponent(src)}&per_page=500`, auth));
        list.filter((it) => !it.source || it.source === src).forEach(keep);
      } catch {
        // Kho này không đọc được tổng: các skill của nó sẽ bị đánh dấu nghi ngờ và không lên bảng.
      }
    }

    const out = new Map<string, RawSkill>();
    const base = (it: Item): RawSkill | undefined => {
      const name = slugOfItem(it);
      const id = idOf(it);
      if (!name || !id) return undefined;
      const url = it.url ?? `https://skills.sh/${id}`;
      const repo = isRepo(it.source) ? it.source!.toLowerCase() : repoFromUrl(it.installUrl ?? undefined);
      return { source: 'skills.sh', name, repo, url, description: it.description, skillsShId: id, metrics: {} };
    };
    for (const it of top) {
      const s = base(it);
      if (s) { s.metrics.installs = totals.get(s.skillsShId!); out.set(s.skillsShId!, s); }
    }
    for (const it of hot) {
      const s = out.get(idOf(it) ?? '') ?? base(it);
      if (!s) continue;
      const total = totals.get(s.skillsShId!);
      const hour = num(it.installs);
      s.metrics.installs = total;
      if (hour !== undefined) s.metrics.installsHour = hour;
      const ch = num(it.change);
      if (ch !== undefined) s.metrics.installsHourChange = ch;
      if (total === undefined || (hour !== undefined && hour >= total)) s.suspect = true;
      s.description ??= it.description;
      out.set(s.skillsShId!, s);
    }
    return { skills: [...out.values()], mentions: [] };
  });
}
