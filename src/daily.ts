// Bước A4 · lần chạy mỗi ngày: tìm bảng gần nhất trước hôm nay (tối đa 7 ngày), dựng bảng mới,
// so hạng (lên, xuống, New), lưu bảng + số liệu, đưa bảng lên làm "mới nhất", xóa bảng cũ hơn 30 ngày.
// Số của nguồn lỗi hôm nay được mang sang từ ngày trước (kèm ngày của số), để mai vẫn tính được mức tăng.
// Không đọc được skills.sh (nguồn duy nhất của Hot Score từ hot-v2), hoặc bảng rỗng: không lưu, không thay bảng của app
// (app vẫn thấy bảng gần nhất, kèm ngày của bảng đó).
import type { Fetcher } from './types.ts';
import { boardDate, buildDay, type Board, type BuildOptions } from './board.ts';
import type { BoardStore } from './store.ts';
import type { Previous } from './score.ts';
import { buildHistory } from './history.ts';
import type { SkillVersions } from './versions.ts';

/** Sổ phiên bản SKILL.md (history/skill-versions.json): đọc đầu lần chạy, ghi sau khi bảng đã đăng; không bao giờ xoá. */
export interface VersionsStore { read(): Promise<SkillVersions | undefined>; write(v: SkillVersions): Promise<void> }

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

export async function runDaily(fetcher: Fetcher, store: BoardStore, o: Omit<BuildOptions, 'previous' | 'previousDays' | 'previousBoard' | 'previousVersions'> & { keepDays?: number; versions?: VersionsStore }): Promise<Board> {
  const today = boardDate(o.now);
  const earlier = (await store.dates()).filter((d) => d < today && dayNumber(today) - dayNumber(d) <= MAX_GAP_DAYS);
  const prevDate = earlier.at(-1);
  const prev = prevDate ? await store.read(prevDate).catch(() => undefined) : undefined;
  const days = prevDate ? dayNumber(today) - dayNumber(prevDate) : 1;

  // Rerun trong ngày phải giữ cảnh báo đã phát hiện ở lần chạy trước.
  const safetyBase = await store.read(today).catch(() => undefined) ?? prev;
  const lastBoard = safetyBase?.board ?? await store.latest().catch(() => undefined);
  // Sổ phiên bản đọc lỗi: không ghi đè sổ cũ trong lần chạy này (giữ nguyên tắc lưu thêm, không ghi đè).
  let versionsReadOk = true;
  const previousVersions = o.versions ? await o.versions.read().catch(() => { versionsReadOk = false; return undefined; }) : undefined;
  const { board, snapshot, safetyWatch, versions } = await buildDay(fetcher, {
    ...o, previous: prev?.snapshot, previousDays: days, previousBoard: lastBoard, previousVersions: previousVersions ?? {},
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
  // hot-v2: Hot Score chỉ đến từ skills.sh. skills.sh lỗi thì không đăng bảng mới: app giữ bảng hôm trước,
  // mọi số trên đó mang đúng ngày của bảng đó (kế hoạch 01/01: nguồn lỗi thì giữ số hôm trước kèm ngày).
  if (missing.has('skills.sh')) return board;

  if (o.versions && !versionsReadOk) board.missing.push({ source: 'skill-versions', error: 'could not read history/skill-versions.json: versions not saved this run' });
  await store.write(today, { board, snapshot: carryForward(prev?.snapshot ?? {}, snapshot, today), safetyWatch });
  await store.publish(board);
  if (o.versions && versionsReadOk) await o.versions.write(versions).catch((e) => console.error(JSON.stringify({ versions: String(e) })));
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
