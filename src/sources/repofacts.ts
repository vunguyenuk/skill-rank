// Số liệu GitHub cho thẻ "Quick stats" (Figma 528:250, Vu duyệt 31/12): đọc thẳng từ GitHub API, không ước tính.
// - forks, license: của cả kho (GET /repos/{repo}). License chỉ lấy mã SPDX GitHub tự nhận ra; "NOASSERTION" thì bỏ.
// - lastCommit, contributors: của riêng thư mục skill (GET /repos/{repo}/commits?path=<thư mục>&per_page=100).
//   contributors đếm tác giả khác nhau trong tối đa 100 commit gần nhất; đủ 100 commit thì ghi contributorsMore
//   để app hiện "100+" thay vì một con số có thể thiếu.
// Gọi lỗi thì bỏ trống phần đó, app ẩn dòng tương ứng.
import type { Fetcher } from '../types.ts';
import { getJson } from '../util.ts';

export interface RepoFacts {
  /** Sao của cả kho (stargazers_count). Chỉ để hiện, không dùng xếp hạng skill. */
  repoStars?: number;
  forks?: number;
  license?: string;
  /** Ngày giờ commit gần nhất chạm vào thư mục skill, ISO 8601 như GitHub ghi. */
  lastCommit?: string;
  contributors?: number;
  contributorsMore?: boolean;
  /** Số commit chạm vào thư mục skill trong 90 ngày tính tới lúc chạy. */
  commits90d?: number;
  /** Đã đọc tới giới hạn 500 commit mà vẫn còn: số thật lớn hơn commits90d. */
  commits90dMore?: boolean;
}

/** Duy trì theo riêng thư mục skill (kế hoạch 01/01): ngày commit cuối và số commit 90 ngày, kèm link nguồn. */
export interface Maintenance {
  status: 'known' | 'unknown';
  /** Vì sao chưa biết, khi status là unknown. */
  reason?: string;
  /** Đường dẫn thư mục skill trong kho ("" là cả kho). */
  path?: string;
  lastCommit?: string;
  commits90d?: number;
  commits90dMore?: boolean;
  /** Trang lịch sử commit của thư mục trên GitHub, để đối chiếu bằng tay. */
  sourceUrl?: string;
  /** Giờ đọc số. */
  checkedAt: string;
}

/** Từ RepoFacts của một skill ra khối duy trì; thiếu kho GitHub hay không đọc được commit thì "unknown" kèm lý do. */
export function maintenanceOf(repo: string | undefined, path: string | undefined, facts: RepoFacts | undefined, checkedAt: string): Maintenance {
  if (!repo) return { status: 'unknown', reason: 'not a GitHub repository', checkedAt };
  if (path === undefined) return { status: 'unknown', reason: 'SKILL.md not found in the repository', checkedAt };
  const dir = skillDir(path);
  const sourceUrl = `https://github.com/${repo}/commits/HEAD/${dir}`.replace(/\/$/, '');
  if (!facts?.lastCommit) return { status: 'unknown', reason: 'GitHub commit history could not be read', path: dir, sourceUrl, checkedAt };
  // Đọc được commit cuối nhưng lỗi khi đọc tiếp trang sau: bỏ trống số 90 ngày, không ghi số thiếu.
  return { status: 'known', path: dir, lastCommit: facts.lastCommit,
    ...(facts.commits90d !== undefined ? { commits90d: facts.commits90d } : {}),
    ...(facts.commits90dMore ? { commits90dMore: true } : {}), sourceUrl, checkedAt };
}

interface RepoBody { stargazers_count?: number; forks_count?: number; license?: { spdx_id?: string | null } | null }
interface CommitItem {
  author?: { login?: string } | null;
  commit?: { author?: { name?: string; email?: string; date?: string }; committer?: { date?: string } };
}

const PAGE = 100;
const MAX_PAGES_90D = 5;
const DAY_MS = 86_400_000;
const commitDate = (c: CommitItem) => c.commit?.committer?.date ?? c.commit?.author?.date;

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
  skills: { key: string; repo?: string; path?: string }[], concurrency = 4, now: Date = new Date()): Promise<Map<string, RepoFacts>> {
  const since = now.getTime() - 90 * DAY_MS;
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
      if (typeof body?.stargazers_count === 'number') facts.repoStars = body.stargazers_count;
      if (typeof body?.forks_count === 'number') facts.forks = body.forks_count;
      const spdx = body?.license?.spdx_id;
      if (spdx && spdx !== 'NOASSERTION') facts.license = spdx;
      if (s.path !== undefined) {
        const dir = skillDir(s.path);
        const url = `https://api.github.com/repos/${s.repo}/commits?per_page=${PAGE}${dir ? `&path=${encodeURIComponent(dir)}` : ''}`;
        try {
          const commits = await getJson<CommitItem[]>(fetcher, url, headers);
          if (Array.isArray(commits) && commits.length > 0) {
            const date = commitDate(commits[0]);
            if (date) facts.lastCommit = date;
            facts.contributors = countAuthors(commits);
            if (commits.length >= PAGE) facts.contributorsMore = true;
            // Số commit 90 ngày: GitHub trả commit mới nhất trước. Cả trang đều trong 90 ngày thì đọc tiếp trang sau.
            const recent = (list: CommitItem[]) => list.filter((c) => { const d = commitDate(c); return d !== undefined && Date.parse(d) >= since; }).length;
            let count = recent(commits);
            let page = commits;
            let more = false;
            for (let p = 2; page.length >= PAGE && recent(page) === page.length; p++) {
              if (p > MAX_PAGES_90D) { more = true; break; }
              try { page = await getJson<CommitItem[]>(fetcher, `${url}&page=${p}`, headers); } catch { count = -1; break; }
              if (!Array.isArray(page)) { count = -1; break; }
              count += recent(page);
            }
            if (count >= 0) facts.commits90d = count;
            if (more) facts.commits90dMore = true;
          } else if (Array.isArray(commits)) {
            facts.commits90d = 0;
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
