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
  /** Mô tả của chính skill, lấy từ dòng `description:` ở phần đầu (frontmatter) của SKILL.md. */
  description?: string;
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

/**
 * Đọc `description` trong phần đầu `---` ... `---` của SKILL.md.
 * Nhận một dòng (có hoặc không có ngoặc kép) và kiểu nhiều dòng `|` / `>`.
 * Không có phần đầu hoặc không có description thì trả undefined, không lấy chữ nào khác thay vào.
 */
export function readFrontmatterDescription(text: string): string | undefined {
  const lines = text.replace(/^\uFEFF/, '').split(/\r?\n/);
  if (lines[0]?.trim() !== '---') return undefined;
  const end = lines.findIndex((l, i) => i > 0 && /^(---|\.\.\.)\s*$/.test(l));
  if (end < 0) return undefined;
  const head = lines.slice(1, end);
  const at = head.findIndex((l) => /^description\s*:/.test(l));
  if (at < 0) return undefined;
  let value = head[at].replace(/^description\s*:\s*/, '');
  if (/^[|>][+-]?\s*$/.test(value)) {
    const block: string[] = [];
    for (const l of head.slice(at + 1)) {
      if (l.trim() !== '' && !/^\s/.test(l)) break;
      block.push(l.trim());
    }
    value = block.join(value.startsWith('|') ? '\n' : ' ');
  } else {
    // Giá trị một dòng có thể tràn sang các dòng thụt vào ngay sau nó.
    for (const l of head.slice(at + 1)) {
      if (!/^\s+\S/.test(l)) break;
      value += ' ' + l.trim();
    }
    value = value.trim();
    const q = value[0];
    if ((q === '"' || q === "'") && value.endsWith(q) && value.length >= 2) {
      value = value.slice(1, -1);
      value = q === '"' ? value.replace(/\\"/g, '"').replace(/\\n/g, ' ') : value.replace(/''/g, "'");
    }
  }
  const clean = value.replace(/\s+/g, ' ').trim();
  return clean === '' ? undefined : clean;
}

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
      const description = readFrontmatterDescription(text);
      out.set(s.key, { path: file.path, words: countWords(text), bytes: file.size ?? new TextEncoder().encode(text).length, ...(description ? { description } : {}) });
    } catch {
      // Không tải được file: để trống.
    }
  }
  return out;
}
