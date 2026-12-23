import { readFileSync } from 'node:fs';
import type { Fetcher } from '../src/types.ts';
import { net } from '../src/util.ts';

// Test không chờ 3 giây trước khi thử lại.
net.retryDelayMs = 0;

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

/** Đường giả cho skills.sh: bảng Hot (lượt cài trong giờ), All Time (tổng), trang kiểm an toàn (mặc định đủ 3 pass). */
export const skillsSh = (day: 1 | 2, audit = 'skillssh-audit-pass.json'): Record<string, string> => ({
  'skills/audit/': audit,
  'view=hot': day === 1 ? 'skillssh-hot.json' : 'skillssh-hot-day2.json',
  'view=all-time': day === 1 ? 'skillssh-alltime.json' : 'skillssh-alltime-day2.json',
});
export const SKILLS_DAY1 = skillsSh(1);
export const SKILLS_DAY2 = skillsSh(2);
