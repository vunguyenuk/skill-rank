// Độ dài thật của skill: đọc file SKILL.md trong kho GitHub và đếm chữ.
// Đây là phần Claude đọc vào khi dùng skill, nên app ghi là "Length when loaded".
// Chỉ ghi số đếm được từ file thật; không tìm ra file thì để trống, không ước lượng.
import type { Fetcher } from '../types.ts';
import { getJson, getText } from '../util.ts';

export interface SkillSize {
  /** Đường dẫn của SKILL.md trong kho. */
  path: string;
  /** Số chữ (tách theo khoảng trắng) của cả file. */
  words: number;
  /** Số byte của file, theo GitHub. */
  bytes: number;
}

interface TreeEntry { path: string; type: string; size?: number }

const lower = (s: string) => s.toLowerCase();

/** Chọn SKILL.md của đúng skill trong kho: thư mục trùng tên skill, hoặc file duy nhất của kho. */
export function pickSkillFile(entries: TreeEntry[], slug: string): TreeEntry | undefined {
  const files = entries.filter((e) => e.type === 'blob' && /(^|\/)SKILL\.md$/i.test(e.path));
  const want = lower(slug);
  const byDir = files.filter((e) => {
    const parts = e.path.split('/');
    return parts.length >= 2 && lower(parts[parts.length - 2]) === want;
  });
  if (byDir.length === 1) return byDir[0];
  if (byDir.length > 1) return byDir.sort((a, b) => a.path.split('/').length - b.path.split('/').length)[0];
  return files.length === 1 ? files[0] : undefined;
}

export const countWords = (text: string) => (text.trim().match(/\S+/g) ?? []).length;

/** Đo độ dài cho từng skill { key, repo, slug }. Kho lỗi, quá lớn hoặc không có SKILL.md: bỏ qua skill đó. */
export async function readSkillSizes(fetcher: Fetcher, token: string | undefined, skills: { key: string; repo?: string; slug: string }[]): Promise<Map<string, SkillSize>> {
  const headers: Record<string, string> = token ? { authorization: `Bearer ${token}` } : {};
  const trees = new Map<string, Promise<TreeEntry[] | undefined>>();
  const tree = (repo: string) => {
    if (!trees.has(repo)) {
      trees.set(repo, getJson<{ tree?: TreeEntry[]; truncated?: boolean }>(fetcher, `https://api.github.com/repos/${repo}/git/trees/HEAD?recursive=1`, headers)
        .then((b) => (b.tree ?? []))
        .catch(() => undefined));
    }
    return trees.get(repo)!;
  };
  const out = new Map<string, SkillSize>();
  for (const s of skills) {
    if (!s.repo) continue;
    const entries = await tree(s.repo);
    if (!entries) continue;
    const file = pickSkillFile(entries, s.slug);
    if (!file) continue;
    try {
      const text = await getText(fetcher, `https://raw.githubusercontent.com/${s.repo}/HEAD/${file.path.split('/').map(encodeURIComponent).join('/')}`);
      out.set(s.key, { path: file.path, words: countWords(text), bytes: file.size ?? new TextEncoder().encode(text).length });
    } catch {
      // Không tải được file: để trống.
    }
  }
  return out;
}
