// Độ dài thật của skill: đọc file SKILL.md trong kho GitHub và đếm chữ.
// Đây là phần Claude đọc vào khi dùng skill, nên app ghi là "Length when loaded".
// Chỉ ghi số đếm được từ file thật; không tìm ra file thì để trống, không ước lượng.
import { createHash } from 'node:crypto';
import type { Fetcher } from '../types.ts';
import { getJson, getText } from '../util.ts';
import { scanSkill, type SignalReport } from './signals.ts';

export interface SkillSize {
  /** Đường dẫn của SKILL.md trong kho. */
  path: string;
  /** Số chữ (tách theo khoảng trắng) của cả file. */
  words: number;
  /** Số byte của file, theo GitHub. */
  bytes: number;
  /** Mô tả của chính skill, lấy từ dòng `description:` ở phần đầu (frontmatter) của SKILL.md. */
  description?: string;
  /** Những gì đọc được từ chính file và thư mục của skill (30/12). Không có khi không tải được SKILL.md. */
  file?: SkillFileFacts;
  /** `name` trong phần đầu SKILL.md, đúng chữ tác giả ghi (để đếm token phần mô tả). */
  frontName?: string;
  /** Nguyên văn SKILL.md, chỉ dùng trong lúc chạy để đếm token; không ghi lên bảng. */
  text?: string;
  /** Dấu vân tay nội dung SKILL.md: "sha256:" + mã hex của đúng các byte trong file. */
  fingerprint?: string;
  /** Dấu hiệu "skill đụng tới đâu" trong SKILL.md và script của thư mục skill (sources/signals.ts). */
  signals?: SignalReport;
}

/** Dấu vân tay của nội dung file. Đổi một ký tự là đổi dấu vân tay. */
export const fingerprintOf = (text: string) => `sha256:${createHash('sha256').update(text, 'utf8').digest('hex')}`;

const SIGNAL_SCRIPT = /\.(sh|bash|zsh|py|js|mjs|cjs|ts|rb|ps1)$/i;
const MAX_SCRIPTS = 8;
const MAX_SCRIPT_BYTES = 100_000;

/** Script trong thư mục skill sẽ đọc để tìm dấu hiệu: tối đa 8 file, mỗi file tối đa 100 KB, theo thứ tự đường dẫn. */
export function scriptsToScan(entries: TreeEntry[], skillPath: string): TreeEntry[] {
  const dir = skillPath.includes('/') ? skillPath.slice(0, skillPath.lastIndexOf('/') + 1) : '';
  return entries
    .filter((e) => e.type === 'blob' && e.path.startsWith(dir) && SIGNAL_SCRIPT.test(e.path)
      && !/(^|\/)node_modules\//.test(e.path) && (e.size ?? 0) <= MAX_SCRIPT_BYTES)
    .sort((a, b) => a.path.localeCompare(b.path))
    .slice(0, MAX_SCRIPTS);
}

export interface SkillFileFacts {
  /** `compatibility` trong phần đầu SKILL.md, đúng chữ tác giả ghi; null khi tác giả không ghi. */
  compatibility: string | null;
  /** `license` trong phần đầu SKILL.md, đúng chữ tác giả ghi; null khi không ghi. */
  license: string | null;
  /** `allowed-tools` trong phần đầu SKILL.md; rỗng khi không ghi. */
  allowedTools: string[];
  /** Số lệnh terminal trong SKILL.md, đếm theo countShellCommands. */
  shellCommands: number;
  /** Số file script (.sh .py .js .ts) trong thư mục của skill, theo cây kho GitHub. */
  scriptFiles: number;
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

type FrontValue = string | string[];

const unquote = (value: string): string => {
  const v = value.trim();
  const q = v[0];
  if ((q === '"' || q === "'") && v.endsWith(q) && v.length >= 2) {
    const inner = v.slice(1, -1);
    return q === '"' ? inner.replace(/\\"/g, '"').replace(/\\n/g, ' ') : inner.replace(/''/g, "'");
  }
  return v;
};

/**
 * Đọc phần đầu `---` ... `---` của SKILL.md thành các khóa cấp ngoài cùng.
 * Nhận giá trị một dòng (có hoặc không ngoặc), dòng tràn thụt vào, kiểu nhiều dòng `|` / `>`,
 * danh sách `- mục` và danh sách `[a, b]`. Không có phần đầu thì trả Map rỗng.
 */
export function readFrontmatter(text: string): Map<string, FrontValue> {
  const out = new Map<string, FrontValue>();
  const lines = text.replace(/^\uFEFF/, '').split(/\r?\n/);
  if (lines[0]?.trim() !== '---') return out;
  const end = lines.findIndex((l, i) => i > 0 && /^(---|\.\.\.)\s*$/.test(l));
  if (end < 0) return out;
  const head = lines.slice(1, end);
  for (let i = 0; i < head.length; i++) {
    const m = /^([A-Za-z0-9_-]+)\s*:\s*(.*)$/.exec(head[i]);
    if (!m) continue;
    const key = m[1];
    let value = m[2];
    const rest: string[] = [];
    let j = i + 1;
    while (j < head.length && (head[j].trim() === '' || /^\s/.test(head[j]))) { rest.push(head[j]); j++; }
    i = j - 1;
    if (/^[|>][+-]?\s*$/.test(value)) {
      out.set(key, rest.map((l) => l.trim()).join(value.startsWith('|') ? '\n' : ' ').trim());
    } else if (value.trim() === '' && rest.some((l) => /^\s*-\s+/.test(l))) {
      out.set(key, rest.filter((l) => /^\s*-\s+/.test(l)).map((l) => unquote(l.replace(/^\s*-\s+/, ''))).filter(Boolean));
    } else if (/^\[.*\]$/.test(value.trim())) {
      out.set(key, value.trim().slice(1, -1).split(',').map(unquote).filter(Boolean));
    } else {
      for (const l of rest) if (l.trim() !== '') value += ' ' + l.trim();
      out.set(key, unquote(value));
    }
  }
  return out;
}

const asText = (v: FrontValue | undefined): string | undefined => {
  if (v === undefined) return undefined;
  const t = (Array.isArray(v) ? v.join(', ') : v).replace(/\s+/g, ' ').trim();
  return t === '' ? undefined : t;
};

/**
 * Đọc `description` trong phần đầu `---` ... `---` của SKILL.md.
 * Không có phần đầu hoặc không có description thì trả undefined, không lấy chữ nào khác thay vào.
 */
export function readFrontmatterDescription(text: string): string | undefined {
  return asText(readFrontmatter(text).get('description'));
}

/** `allowed-tools` có thể là danh sách hoặc một dòng ngăn bằng dấu phẩy/khoảng trắng ("Read, Grep" hay "Bash Read"). */
export function readAllowedTools(v: FrontValue | undefined): string[] {
  if (v === undefined) return [];
  const items = Array.isArray(v) ? v : v.split(v.includes(',') ? ',' : /\s+/);
  return items.map((t) => t.trim()).filter(Boolean);
}

const SHELL_FENCE = /^(bash|sh|shell|zsh|console|terminal)$/i;
const COMMAND_WORD = /^(?:\$\s*)?(npm|npx|curl|pip3?|sudo)\b/;

/**
 * Đếm lệnh terminal trong SKILL.md, đúng như chữ trong file:
 * - mỗi dòng có chữ (không phải chú thích #) trong khối ```bash/sh/shell/zsh/console là một lệnh;
 *   dòng kết thúc bằng `\` nối với dòng sau thành một lệnh;
 * - ngoài các khối đó, mỗi dòng trong khối code khác và mỗi đoạn `code` trên một dòng
 *   mở đầu bằng npm, npx, curl, pip, pip3 hoặc sudo là một lệnh.
 */
export function countShellCommands(text: string): number {
  let count = 0;
  let fence: string | null = null;
  let continued = false;
  for (const raw of text.split(/\r?\n/)) {
    const line = raw.trim();
    const open = /^(```|~~~)\s*([A-Za-z0-9_-]*)/.exec(line);
    if (open) {
      if (fence === null) { fence = open[2] || ''; continued = false; continue; }
      fence = null; continued = false; continue;
    }
    if (fence !== null) {
      if (SHELL_FENCE.test(fence)) {
        if (line === '' || line.startsWith('#')) { continued = false; continue; }
        if (!continued) count++;
        continued = line.endsWith('\\');
      } else if (COMMAND_WORD.test(line)) count++;
      continue;
    }
    for (const m of line.matchAll(/`([^`]+)`/g)) if (COMMAND_WORD.test(m[1].trim())) count++;
  }
  return count;
}

const SCRIPT_EXT = /\.(sh|py|js|ts)$/i;

/** Số file script trong thư mục chứa SKILL.md (tính cả thư mục con), theo cây kho. */
export function countScriptFiles(entries: TreeEntry[], skillPath: string): number {
  const dir = skillPath.includes('/') ? skillPath.slice(0, skillPath.lastIndexOf('/') + 1) : '';
  return entries.filter((e) => e.type === 'blob' && e.path.startsWith(dir) && SCRIPT_EXT.test(e.path)
    && !/(^|\/)node_modules\//.test(e.path)).length;
}

/** Gom các điều đọc được từ SKILL.md và thư mục skill. */
export function readSkillFileFacts(text: string, entries: TreeEntry[], skillPath: string): SkillFileFacts {
  const front = readFrontmatter(text);
  return {
    compatibility: asText(front.get('compatibility')) ?? null,
    license: asText(front.get('license')) ?? null,
    allowedTools: readAllowedTools(front.get('allowed-tools')),
    shellCommands: countShellCommands(text),
    scriptFiles: countScriptFiles(entries, skillPath),
  };
}

const rawUrl = (repo: string, path: string) => `https://raw.githubusercontent.com/${repo}/HEAD/${path.split('/').map(encodeURIComponent).join('/')}`;

/** Đo độ dài cho từng skill { key, repo, slug }. Kho lỗi, quá lớn hoặc không có SKILL.md: bỏ qua skill đó. */
/** deadline: quá giờ này thì không đọc script nữa (skill đó không có signals), để lần chạy hằng ngày không quá 300 giây. */
export async function readSkillSizes(fetcher: Fetcher, token: string | undefined, skills: { key: string; repo?: string; slug: string }[], deadline = Infinity): Promise<Map<string, SkillSize>> {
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
      const text = await getText(fetcher, rawUrl(s.repo, file.path));
      const description = readFrontmatterDescription(text);
      const frontName = asText(readFrontmatter(text).get('name'));
      // Đọc các script cùng lúc (tối đa 8). Hết giờ, hay có file đọc lỗi, thì không ghi dấu hiệu cho skill này,
      // vì báo cáo thiếu file có thể bị đọc nhầm là "không có dấu hiệu".
      const picked = Date.now() < deadline ? scriptsToScan(entries, file.path) : undefined;
      const scripts = picked && await Promise.all(picked.map(async (sf) => ({ path: sf.path, text: await getText(fetcher, rawUrl(s.repo!, sf.path)) })))
        .catch(() => undefined);
      out.set(s.key, {
        path: file.path, words: countWords(text), bytes: file.size ?? new TextEncoder().encode(text).length,
        ...(description ? { description } : {}),
        ...(frontName ? { frontName } : {}),
        text,
        fingerprint: fingerprintOf(text),
        ...(scripts ? { signals: scanSkill([{ path: file.path, text }, ...scripts]) } : {}),
        file: readSkillFileFacts(text, entries, file.path),
      });
    } catch {
      // Không tải được file: để trống.
    }
  }
  return out;
}
