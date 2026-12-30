// Tệp lịch sử cho biểu đồ ở màn chi tiết của app: điểm và hạng của từng skill trên bảng mỗi ngày,
// 30 ngày gần nhất, lấy đúng từ các bảng đã lưu (days/<ngày>.json). Ngày không có bảng, hoặc skill không
// có trên bảng ngày đó, thì không có số: không ước tính, không lấp chỗ trống.
import type { Board } from './board.ts';
import type { GainBasis } from './score.ts';

export interface HistoryPoint {
  rank: number;
  score: number;
  /** Tổng lượt cài trên bảng ngày đó; không có khi nguồn không ghi lượt cài. */
  installs?: number;
  /** Mức tăng một ngày trên bảng ngày đó, cùng gainBasis ("none" là chưa có số hôm trước để so). */
  gain?: number;
  gainBasis?: GainBasis;
}

export interface History {
  /** Ngày của bảng mới nhất. */
  date: string;
  /** Các ngày có bảng trong 30 ngày tính tới hôm nay, tăng dần. */
  days: string[];
  /** Theo khóa skill trên bảng hôm nay: ngày → hạng và điểm trên bảng ngày đó. */
  skills: Record<string, Record<string, HistoryPoint>>;
}

const dayNumber = (d: string) => Date.parse(`${d}T00:00:00Z`) / 86_400_000;

/** boards: các bảng đã lưu (cả hôm nay), mỗi bảng một ngày. Chỉ giữ skill có trên bảng hôm nay. */
export function buildHistory(today: Board, boards: Board[], windowDays = 30): History {
  const inWindow = boards
    .filter((b) => b.date <= today.date && dayNumber(today.date) - dayNumber(b.date) < windowDays)
    .sort((a, b) => a.date.localeCompare(b.date));
  const byDay = new Map(inWindow.map((b) => [b.date, b]));
  byDay.set(today.date, today);
  const days = [...byDay.keys()].sort();

  const skills: History['skills'] = {};
  for (const s of today.skills) {
    const names = new Set([s.key, ...(s.aliases ?? [])]);
    const points: Record<string, HistoryPoint> = {};
    for (const d of days) {
      const hit = byDay.get(d)!.skills.find((x) => names.has(x.key) || (x.aliases ?? []).some((a) => names.has(a)));
      if (hit) points[d] = {
        rank: hit.rank, score: hit.score,
        ...(hit.installs !== undefined ? { installs: hit.installs } : {}),
        ...(hit.gain !== undefined ? { gain: hit.gain, gainBasis: hit.gainBasis } : {}),
      };
    }
    skills[s.key] = points;
  }
  return { date: today.date, days, skills };
}
