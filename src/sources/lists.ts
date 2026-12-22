// Danh sách soạn tay trên GitHub (awesome lists, VoltAgent) và kho skill chính thức của Anthropic.
// Không có số liệu hot; dùng để phát hiện skill và gắn nhãn "nguồn tin cậy".
import type { Fetcher, RawSkill, SourceId, SourceResult } from '../types.ts';
import { getJson, getText, repoFromUrl, safely } from '../util.ts';

export const AWESOME_LISTS = ['travisvn/awesome-claude-skills', 'VoltAgent/awesome-agent-skills', 'ComposioHQ/awesome-claude-skills'];

/** Đọc các dòng "- [Tên](https://github.com/owner/repo) - mô tả" trong README. */
export function parseMarkdownList(md: string, source: SourceId): RawSkill[] {
  const out = new Map<string, RawSkill>();
  for (const line of md.split('\n')) {
    const m = /^\s*[-*]\s+\*{0,2}\[([^\]]+)\]\((https?:\/\/[^)\s]+)\)\*{0,2}\s*(?:[-–—:]\s*(.*))?$/.exec(line);
    if (!m) continue;
    const repo = repoFromUrl(m[2]);
    if (!repo) continue;
    const key = `${repo}|${m[1].toLowerCase()}`;
    if (!out.has(key)) out.set(key, { source, name: m[1].trim(), repo, url: m[2], description: m[3]?.trim() || undefined, metrics: {} });
  }
  return [...out.values()];
}

export function readAwesomeLists(fetcher: Fetcher, lists = AWESOME_LISTS): Promise<SourceResult> {
  return safely('awesome-list', async () => {
    const skills: RawSkill[] = [];
    const errors: string[] = [];
    for (const l of lists) {
      try { skills.push(...parseMarkdownList(await getText(fetcher, `https://raw.githubusercontent.com/${l}/HEAD/README.md`), 'awesome-list')); }
      catch (e) { errors.push(`${l}: ${e instanceof Error ? e.message : e}`); }
    }
    if (skills.length === 0 && errors.length) throw new Error(errors.join('; '));
    return { skills, mentions: [] };
  });
}

interface Content { name: string; type: string; html_url: string; path: string }

/** Thư mục skills/ của kho anthropics/skills: mỗi thư mục con là một skill. */
export function readAnthropic(fetcher: Fetcher, token: string | undefined): Promise<SourceResult> {
  return safely('anthropic', async () => {
    const headers: Record<string, string> = token ? { authorization: `Bearer ${token}` } : {};
    const items = await getJson<Content[]>(fetcher, 'https://api.github.com/repos/anthropics/skills/contents/skills', headers);
    const skills: RawSkill[] = items.filter((c) => c.type === 'dir').map((c) => ({
      source: 'anthropic', name: c.name, repo: 'anthropics/skills', url: c.html_url, skillsShId: `anthropics/skills/${c.name}`, metrics: {} }));
    return { skills, mentions: [] };
  });
}
