// Bước A4 · lần chạy mỗi ngày: tìm bảng gần nhất trước hôm nay (tối đa 7 ngày), dựng bảng mới,
// so hạng (lên, xuống, New), lưu bảng + số liệu, đưa bảng lên làm "mới nhất", xóa bảng cũ hơn 30 ngày.
// Số của nguồn lỗi hôm nay được mang sang từ ngày trước (kèm ngày của số), để mai vẫn tính được mức tăng.
// Không đọc được cả skills.sh lẫn GitHub, hoặc bảng rỗng: không lưu, không thay bảng của app (app vẫn thấy bảng gần nhất).
import type { Fetcher } from './types.ts';
import { boardDate, buildDay, type Board, type BuildOptions } from './board.ts';
import type { BoardStore } from './store.ts';
import type { Previous } from './score.ts';
import { buildHistory } from './history.ts';

const MAX_GAP_DAYS = 7;
const dayNumber = (d: string) => Date.parse(`${d}T00:00:00Z`) / 86_400_000;

/** Ghép số hôm nay lên số mang sang; bỏ số cũ hơn 7 ngày. */
function carryForward(prev: Previous, today: Previous, todayDate: string): Previous {
  const fresh = (at?: string) => at !== undefined && dayNumber(todayDate) - dayNumber(at) <= MAX_GAP_DAYS;
  const out: Previous = {};
  for (const [k, v] of Object.entries(prev)) {
    const e: Previous[string] = {};
    if (v.installs !== undefined && fresh(v.installsAt)) { e.installs = v.installs; e.installsAt = v.installsAt; }
    if (v.stars !== undefined && fresh(v.starsAt)) { e.stars = v.stars; e.starsAt = v.starsAt; e.starsFrom = v.starsFrom; }
    if (Object.keys(e).length) out[k] = e;
  }
  for (const [k, v] of Object.entries(today)) {
    const e = { ...(out[k] ?? {}) };
    if (v.installs !== undefined) { e.installs = v.installs; e.installsAt = v.installsAt; }
    if (v.stars !== undefined) { e.stars = v.stars; e.starsAt = v.starsAt; e.starsFrom = v.starsFrom; }
    out[k] = e;
  }
  return out;
}

export async function runDaily(fetcher: Fetcher, store: BoardStore, o: Omit<BuildOptions, 'previous' | 'previousDays'> & { keepDays?: number }): Promise<Board> {
  const today = boardDate(o.now);
  const earlier = (await store.dates()).filter((d) => d < today && dayNumber(today) - dayNumber(d) <= MAX_GAP_DAYS);
  const prevDate = earlier.at(-1);
  const prev = prevDate ? await store.read(prevDate).catch(() => undefined) : undefined;
  const days = prevDate ? dayNumber(today) - dayNumber(prevDate) : 1;

  // Rerun trong ngày phải giữ cảnh báo đã phát hiện ở lần chạy trước.
  const safetyBase = await store.read(today).catch(() => undefined) ?? prev;
  const lastBoard = safetyBase?.board ?? await store.latest().catch(() => undefined);
  const { board, snapshot, safetyWatch } = await buildDay(fetcher, {
    ...o, previous: prev?.snapshot, previousDays: days,
    previousSafety: { notices: lastBoard?.safetyNotices, watch: safetyBase?.safetyWatch, listedKeys: lastBoard?.skills.map((s) => s.key) },
  });
  const hasPrevBoard = !!prev && prev.board.skills.length > 0;
  if (hasPrevBoard && prevDate) {
    board.comparedTo = prevDate;
    const before = new Map<string, number>();
    for (const s of prev!.board.skills) for (const k of [s.key, ...(s.aliases ?? [])]) if (!before.has(k)) before.set(k, s.rank);
    for (const s of board.skills) {
      const r = [s.key, ...s.aliases].map((k) => before.get(k)).find((v) => v !== undefined);
      s.rankChange = r === undefined ? null : r - s.rank;
      s.isNew = r === undefined;
    }
  }

  const missing = new Set(board.missing.map((m) => m.source));
  // Không đọc được nguồn nào để xét: giữ bảng cũ. Đọc được nhưng lọc an toàn bỏ hết: vẫn lưu bảng rỗng,
  // để app không còn thấy bảng cũ có thể chứa skill độc.
  const screenedSome = (board.safety?.considered ?? 0) > 0;
  if ((board.skills.length === 0 && !screenedSome) || (missing.has('skills.sh') && missing.has('github'))) return board;

  await store.write(today, { board, snapshot: carryForward(prev?.snapshot ?? {}, snapshot, today), safetyWatch });
  await store.publish(board);
  const keep = o.keepDays ?? 30;
  for (const d of await store.dates()) if (dayNumber(today) - dayNumber(d) >= keep) await store.remove(d);
  // Tệp lịch sử dựng từ các bảng còn lưu. Lỗi ở bước này không làm hỏng bảng đã đăng.
  try {
    const boards = [];
    for (const d of await store.dates()) {
      if (d === today) continue;
      const rec = await store.read(d).catch(() => undefined);
      if (rec) boards.push(rec.board);
    }
    await store.publishHistory(buildHistory(board, boards, keep));
  } catch (e) {
    console.error(JSON.stringify({ history: String(e) }));
  }
  return board;
}
