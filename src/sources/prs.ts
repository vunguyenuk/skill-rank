// Độ đều của PR: trong 7 ngày qua kho có bao nhiêu PR mới, rải ra bao nhiêu ngày.
// GitHub search/issues, giới hạn 30 lượt/phút khi có mã, nên chỉ hỏi cho các skill đầu bảng.
import type { Fetcher } from '../types.ts';
import { getJson } from '../util.ts';
import type { PrActivity } from '../score.ts';

const vnDay = (iso: string) => new Date(iso).toLocaleDateString('en-CA', { timeZone: 'Asia/Ho_Chi_Minh' });

export async function readPrActivity(fetcher: Fetcher, token: string | undefined, repos: string[], now: Date): Promise<Map<string, PrActivity>> {
  const since = new Date(now.getTime() - 7 * 24 * 3600 * 1000).toISOString().slice(0, 10);
  const headers: Record<string, string> = token ? { authorization: `Bearer ${token}` } : {};
  const out = new Map<string, PrActivity>();
  for (const repo of repos) {
    try {
      const q = encodeURIComponent(`repo:${repo} is:pr created:>=${since}`);
      const body = await getJson<{ total_count?: number; items?: { created_at: string }[] }>(fetcher,
        `https://api.github.com/search/issues?q=${q}&per_page=100`, headers);
      const items = body.items ?? [];
      // 7 ngày tính theo giờ có thể chạm 8 ngày lịch: giữ tối đa 7.
      out.set(repo, { prs7d: body.total_count ?? items.length, prDays7d: Math.min(7, new Set(items.map((i) => vnDay(i.created_at))).size) });
    } catch {
      // Kho lỗi (riêng tư, bị xóa, hết lượt): bỏ qua, skill đó chỉ không có điểm PR.
    }
  }
  return out;
}
