// GitHub: tìm kho skill theo chủ đề (topic). Số sao lấy mỗi ngày để tự tính mức tăng 24 giờ ở bước A3/A4.
import type { Fetcher, RawSkill, SourceResult } from '../types.ts';
import { getJson, safely } from '../util.ts';

export const SKILL_TOPICS = ['claude-skills', 'agent-skills', 'claude-code-skills', 'anthropic-skills'];

interface Repo { full_name: string; html_url: string; description: string | null; stargazers_count: number; name: string }

/** pushedSince: "YYYY-MM-DD", chỉ lấy kho có cập nhật từ ngày này. */
export function readGitHub(fetcher: Fetcher, token: string | undefined, pushedSince: string, perTopic = 50): Promise<SourceResult> {
  return safely('github', async () => {
    const headers: Record<string, string> = token ? { authorization: `Bearer ${token}` } : {};
    const seen = new Map<string, RawSkill>();
    for (const topic of SKILL_TOPICS) {
      const q = encodeURIComponent(`topic:${topic} pushed:>=${pushedSince}`);
      const body = await getJson<{ items?: Repo[] }>(fetcher,
        `https://api.github.com/search/repositories?q=${q}&sort=stars&order=desc&per_page=${perTopic}`, headers);
      for (const r of body.items ?? []) {
        const repo = r.full_name.toLowerCase();
        if (!seen.has(repo)) seen.set(repo, { source: 'github', name: r.name, repo, url: r.html_url,
          description: r.description ?? undefined, metrics: { stars: r.stargazers_count } });
      }
    }
    return { skills: [...seen.values()], mentions: [] };
  });
}
