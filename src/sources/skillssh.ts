// skills.sh: bảng "hot" so lượt cài giờ vừa qua với cùng giờ hôm qua.
// API: GET https://skills.sh/api/v1/skills?view=hot, cần mã Vercel OIDC (chỉ có khi chạy trên Vercel).
// Trường theo tài liệu skills.sh/docs/api (đọc 20/12/2026): installs = tổng lượt cài (đã bỏ trùng),
// change = lượt cài giờ này trừ cùng giờ hôm qua, isDuplicate = bản sao/fork. Mức tăng 24 giờ tự tính ở A3 từ bảng hôm qua.
import type { Fetcher, RawSkill, SourceResult } from '../types.ts';
import { getJson, num, repoFromUrl, safely } from '../util.ts';

interface Item { id?: string; slug?: string; name?: string; skill?: string; source?: string; description?: string;
  installs?: number; change?: number; url?: string; installUrl?: string | null; isDuplicate?: boolean }

export function readSkillsSh(fetcher: Fetcher, oidcToken: string | undefined, limit = 100): Promise<SourceResult> {
  return safely('skills.sh', async () => {
    if (!oidcToken) throw new Error('missing Vercel OIDC token');
    const body = await getJson<{ skills?: Item[]; data?: Item[]; items?: Item[] }>(
      fetcher, `https://skills.sh/api/v1/skills?view=hot&limit=${limit}`, { authorization: `Bearer ${oidcToken}` });
    const items = body.skills ?? body.data ?? body.items ?? [];
    const skills: RawSkill[] = items.filter((it) => !it.isDuplicate).map((it) => {
      const name = it.slug ?? it.name ?? it.skill ?? '';
      const url = it.url ?? (it.source ? `https://skills.sh/${it.source}/${name}` : '');
      const repo = it.source && /^[^/]+\/[^/]+$/.test(it.source) ? it.source.toLowerCase() : repoFromUrl(it.installUrl ?? url);
      const metrics: RawSkill['metrics'] = { installs: num(it.installs) };
      const ch = num(it.change);
      if (ch !== undefined) metrics.installsHourChange = ch;
      return { source: 'skills.sh' as const, name, repo, url, description: it.description, metrics };
    }).filter((s) => s.name);
    return { skills, mentions: [] };
  });
}
