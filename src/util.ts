import type { Fetcher, SourceId, SourceResult } from './types.ts';

const RESERVED = new Set(['orgs', 'topics', 'search', 'marketplace', 'features', 'sponsors', 'settings', 'apps', 'collections']);

/** "https://github.com/Owner/Repo/tree/main/x" -> "owner/repo". */
export function repoFromUrl(url: string | undefined | null): string | undefined {
  if (!url) return undefined;
  const m = /github\.com\/([A-Za-z0-9_.-]+)\/([A-Za-z0-9_.-]+)/i.exec(url);
  if (!m) return undefined;
  const owner = m[1].toLowerCase();
  const repo = m[2].toLowerCase().replace(/\.git$/, '');
  if (RESERVED.has(owner)) return undefined;
  return `${owner}/${repo}`;
}

/** Mọi kho GitHub khác nhau xuất hiện trong một đoạn chữ. */
export function reposInText(text: string): string[] {
  const out = new Set<string>();
  for (const m of text.matchAll(/https?:\/\/(?:www\.)?github\.com\/[^\s)\]"'<>]+/gi)) {
    const r = repoFromUrl(m[0]);
    if (r) out.add(r);
  }
  return [...out];
}

/** Giới hạn khi gọi nguồn: mỗi lần chờ tối đa 15 giây, lỗi tạm thời thì thử lại 1 lần sau 3 giây.
 *  Đổi được trong test (đặt retryDelayMs = 0 cho nhanh). */
export const net = { timeoutMs: 15_000, retryDelayMs: 3_000 };

const transient = (status: number) => status === 429 || status >= 500;

/** Gọi một địa chỉ: hết giờ, mất kết nối, 429 hoặc lỗi 5xx thì thử lại đúng 1 lần. Lỗi khác (404, 403…) báo luôn. */
export async function request(fetcher: Fetcher, url: string, init: RequestInit = {}): Promise<Response> {
  for (let attempt = 0; ; attempt++) {
    let res: Response | undefined;
    let error: unknown;
    try {
      res = await fetcher(url, { ...init, signal: AbortSignal.timeout(net.timeoutMs) });
    } catch (e) {
      error = e;
    }
    const retry = attempt === 0 && (error !== undefined || (res !== undefined && transient(res.status)));
    if (!retry) {
      if (error !== undefined) throw error instanceof Error && error.name === 'TimeoutError' ? new Error(`timeout after ${net.timeoutMs} ms for ${url}`) : error;
      return res!;
    }
    await res?.body?.cancel().catch(() => {});
    await new Promise((r) => setTimeout(r, net.retryDelayMs));
  }
}

export async function getJson<T>(fetcher: Fetcher, url: string, headers: Record<string, string> = {}): Promise<T> {
  const res = await request(fetcher, url, { headers: { accept: 'application/json', 'user-agent': 'skillrank-collector', ...headers } });
  if (!res.ok) throw new Error(`HTTP ${res.status} for ${url}`);
  return (await res.json()) as T;
}

export async function getText(fetcher: Fetcher, url: string): Promise<string> {
  const res = await request(fetcher, url, { headers: { 'user-agent': 'skillrank-collector' } });
  if (!res.ok) throw new Error(`HTTP ${res.status} for ${url}`);
  return res.text();
}

/** Bọc một nguồn: lỗi gì cũng trả về kết quả rỗng kèm lý do, không làm hỏng cả bảng. */
export async function safely(source: SourceId, run: () => Promise<Omit<SourceResult, 'source'>>): Promise<SourceResult> {
  try {
    return { source, ...(await run()) };
  } catch (e) {
    return { source, skills: [], mentions: [], error: e instanceof Error ? e.message : String(e) };
  }
}

export function num(v: unknown): number | undefined {
  const n = typeof v === 'string' ? Number(v.replace(/,/g, '')) : typeof v === 'number' ? v : NaN;
  return Number.isFinite(n) ? n : undefined;
}
