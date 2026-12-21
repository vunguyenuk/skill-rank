import { readFileSync } from 'node:fs';
import type { Fetcher } from '../src/types.ts';

export const fixture = (f: string) => readFileSync(new URL(`./fixtures/${f}`, import.meta.url), 'utf8');

/** Giả lập mạng: url chứa chuỗi nào thì trả file mẫu đó. Ghi lại các url đã gọi. */
export function fakeFetch(routes: Record<string, string | number>): Fetcher & { calls: { url: string; headers: Record<string, string> }[] } {
  const calls: { url: string; headers: Record<string, string> }[] = [];
  const f = (async (url: string, init?: RequestInit) => {
    calls.push({ url, headers: (init?.headers ?? {}) as Record<string, string> });
    const key = Object.keys(routes).find((k) => url.includes(k));
    if (key === undefined) return new Response('not found', { status: 404 });
    const v = routes[key];
    if (typeof v === 'number') return new Response('err', { status: v });
    return new Response(fixture(v), { status: 200 });
  }) as Fetcher & { calls: typeof calls };
  f.calls = calls;
  return f;
}
