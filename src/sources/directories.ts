// Các trang danh mục skill: SkillsMP (API), Claude Skills Hub (API), Claude Marketplaces (trang chữ llms-full.txt).
// Hình dạng JSON dựng theo trang giới thiệu API của từng nơi (21/12/2026); kiểm lại khi chạy thật.
import type { Fetcher, RawSkill, SourceResult } from '../types.ts';
import { getJson, getText, num, repoFromUrl, reposInText, safely } from '../util.ts';

interface MpSkill { name?: string; description?: string; githubUrl?: string; repoUrl?: string; url?: string; stars?: number; updatedAt?: string }

/** SkillsMP: không khóa được 50 lượt/ngày, nên chỉ gọi ít truy vấn. */
export function readSkillsMp(fetcher: Fetcher, apiKey?: string, queries = ['claude', 'agent']): Promise<SourceResult> {
  return safely('skillsmp', async () => {
    const headers: Record<string, string> = apiKey ? { authorization: `Bearer ${apiKey}` } : {};
    const out = new Map<string, RawSkill>();
    for (const q of queries) {
      const body = await getJson<{ data?: { skills?: MpSkill[] } }>(fetcher,
        `https://skillsmp.com/api/v1/skills/search?q=${encodeURIComponent(q)}&sortBy=recent`, headers);
      for (const s of body.data?.skills ?? []) {
        const url = s.githubUrl ?? s.repoUrl ?? s.url ?? '';
        const key = `${s.name}|${url}`;
        if (!s.name || out.has(key)) continue;
        out.set(key, { source: 'skillsmp', name: s.name, repo: repoFromUrl(url), url, description: s.description, metrics: { stars: num(s.stars) } });
      }
    }
    return { skills: [...out.values()], mentions: [] };
  });
}

// API thật trả kho ở trường source: { repo: "owner/repo", url } (đọc 22/12/2026); các trường còn lại để phòng bản cũ.
// stars ở đây là sao của cả kho, không riêng skill.
interface HubItem { name?: string; description?: string; stars?: number; url?: string; source_url?: string; github?: string;
  source?: { repo?: string; url?: string } }

export function readClaudeSkillsHub(fetcher: Fetcher, query = ''): Promise<SourceResult> {
  return safely('claude-skills-hub', async () => {
    const body = await getJson<{ results?: HubItem[]; items?: HubItem[]; data?: HubItem[] }>(fetcher,
      `https://claudeskills.info/api/v1/search?type=skill&q=${encodeURIComponent(query)}`);
    const items = body.results ?? body.items ?? body.data ?? [];
    const skills: RawSkill[] = items.filter((i) => i.name).map((i) => {
      const url = i.source?.url ?? i.source_url ?? i.github ?? i.url ?? '';
      const repo = i.source?.repo && /^[^/\s]+\/[^/\s]+$/.test(i.source.repo) ? i.source.repo.toLowerCase() : repoFromUrl(url);
      return { source: 'claude-skills-hub', name: i.name!, repo, url, description: i.description, metrics: { stars: num(i.stars) } };
    });
    return { skills, mentions: [] };
  });
}

/** llms-full.txt: lấy mọi kho GitHub được nhắc tới, mỗi kho một skill. */
export function readClaudeMarketplaces(fetcher: Fetcher): Promise<SourceResult> {
  return safely('claude-marketplaces', async () => {
    const text = await getText(fetcher, 'https://claudemarketplaces.com/llms-full.txt');
    const skills: RawSkill[] = reposInText(text).map((repo) => ({
      source: 'claude-marketplaces', name: repo.split('/')[1], repo, url: `https://github.com/${repo}`, metrics: {} }));
    return { skills, mentions: [] };
  });
}
