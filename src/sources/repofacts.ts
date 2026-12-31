// Số liệu GitHub cho thẻ "Quick stats" (Figma 528:250, Vu duyệt 31/12): đọc thẳng từ GitHub API, không ước tính.
// - forks, license: của cả kho (GET /repos/{repo}). License chỉ lấy mã SPDX GitHub tự nhận ra; "NOASSERTION" thì bỏ.
// - lastCommit, contributors: của riêng thư mục skill (GET /repos/{repo}/commits?path=<thư mục>&per_page=100).
//   contributors đếm tác giả khác nhau trong tối đa 100 commit gần nhất; đủ 100 commit thì ghi contributorsMore
//   để app hiện "100+" thay vì một con số có thể thiếu.
// Gọi lỗi thì bỏ trống phần đó, app ẩn dòng tương ứng.
import type { Fetcher } from '../types.ts';
import { getJson } from '../util.ts';

export interface RepoFacts {
  forks?: number;
  license?: string;
  /** Ngày giờ commit gần nhất chạm vào thư mục skill, ISO 8601 như GitHub ghi. */
  lastCommit?: string;
  contributors?: number;
  contributorsMore?: boolean;
}

interface RepoBody { forks_count?: number; license?: { spdx_id?: string | null } | null }
interface CommitItem {
  author?: { login?: string } | null;
  commit?: { author?: { name?: string; email?: string; date?: string }; committer?: { date?: string } };
}

const PAGE = 100;

/** Thư mục chứa SKILL.md ("skills/pdf/SKILL.md" → "skills/pdf"); SKILL.md ở gốc kho thì là "" (cả kho). */
export function skillDir(path: string): string {
  return path.includes('/') ? path.slice(0, path.lastIndexOf('/')) : '';
}

/** Đếm tác giả khác nhau: ưu tiên tài khoản GitHub, không có thì dùng email rồi tên trong commit. */
export function countAuthors(commits: CommitItem[]): number {
  const who = new Set<string>();
  for (const c of commits) {
    const id = c.author?.login?.toLowerCase() ?? c.commit?.author?.email?.toLowerCase() ?? c.commit?.author?.name?.toLowerCase();
    if (id) who.add(id);
  }
  return who.size;
}

export async function readRepoFacts(fetcher: Fetcher, token: string | undefined,
  skills: { key: string; repo?: string; path?: string }[], concurrency = 4): Promise<Map<string, RepoFacts>> {
  const headers: Record<string, string> = token ? { authorization: `Bearer ${token}` } : {};
  const repos = new Map<string, Promise<RepoBody | undefined>>();
  const repoOf = (repo: string) => {
    if (!repos.has(repo)) repos.set(repo, getJson<RepoBody>(fetcher, `https://api.github.com/repos/${repo}`, headers).catch(() => undefined));
    return repos.get(repo)!;
  };
  const out = new Map<string, RepoFacts>();
  const queue = skills.filter((s) => s.repo);
  const work = async () => {
    for (let s = queue.shift(); s; s = queue.shift()) {
      const facts: RepoFacts = {};
      const body = await repoOf(s.repo!);
      if (typeof body?.forks_count === 'number') facts.forks = body.forks_count;
      const spdx = body?.license?.spdx_id;
      if (spdx && spdx !== 'NOASSERTION') facts.license = spdx;
      if (s.path !== undefined) {
        const dir = skillDir(s.path);
        const url = `https://api.github.com/repos/${s.repo}/commits?per_page=${PAGE}${dir ? `&path=${encodeURIComponent(dir)}` : ''}`;
        try {
          const commits = await getJson<CommitItem[]>(fetcher, url, headers);
          if (Array.isArray(commits) && commits.length > 0) {
            const date = commits[0].commit?.committer?.date ?? commits[0].commit?.author?.date;
            if (date) facts.lastCommit = date;
            facts.contributors = countAuthors(commits);
            if (commits.length >= PAGE) facts.contributorsMore = true;
          }
        } catch {
          // Không đọc được commit: để trống, app ẩn hai dòng này.
        }
      }
      if (Object.keys(facts).length > 0) out.set(s.key, facts);
    }
  };
  await Promise.all(Array.from({ length: Math.max(1, concurrency) }, work));
  return out;
}
