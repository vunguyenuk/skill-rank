// Bước A4 · nơi lưu bảng. Mỗi ngày một bản: bảng (cho app) + số liệu của mọi skill (để mai tính mức tăng).
// fileStore dùng khi chạy thử trên máy; nơi lưu thật trên mạng (bước A5) chỉ cần làm đủ 5 hàm này.
import { mkdir, readdir, readFile, rm, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import type { Board, SafetyWatchEntry } from './board.ts';
import type { Previous } from './score.ts';
import type { History } from './history.ts';

export interface DayRecord { board: Board; snapshot: Previous; safetyWatch?: SafetyWatchEntry[] }

export interface BoardStore {
  /** Các ngày đã lưu, "YYYY-MM-DD", tăng dần. */
  dates(): Promise<string[]>;
  read(date: string): Promise<DayRecord | undefined>;
  write(date: string, rec: DayRecord): Promise<void>;
  remove(date: string): Promise<void>;
  /** Bảng mới nhất cho app tải (không kèm số liệu nội bộ). */
  latest(): Promise<Board | undefined>;
  publish(board: Board): Promise<void>;
  /** Tệp lịch sử cho biểu đồ của app (history.json). */
  publishHistory(history: History): Promise<void>;
  history(): Promise<History | undefined>;
}

const DATE = /^\d{4}-\d{2}-\d{2}$/;

export function memoryStore(): BoardStore {
  const days = new Map<string, DayRecord>();
  let last: Board | undefined;
  let hist: History | undefined;
  const copy = <T>(v: T): T => structuredClone(v);
  return {
    dates: async () => [...days.keys()].sort(),
    read: async (d) => (days.has(d) ? copy(days.get(d)!) : undefined),
    write: async (d, rec) => { if (!DATE.test(d)) throw new Error(`bad date ${d}`); days.set(d, copy(rec)); },
    remove: async (d) => { days.delete(d); },
    latest: async () => (last ? copy(last) : undefined),
    publish: async (b) => { last = copy(b); },
    publishHistory: async (h) => { hist = copy(h); },
    history: async () => (hist ? copy(hist) : undefined),
  };
}

/** Lưu ra thư mục: <dir>/<ngày>.json và <dir>/latest.json. */
export function fileStore(dir: string): BoardStore {
  const path = (name: string) => join(dir, `${name}.json`);
  const readJson = async <T>(name: string): Promise<T | undefined> => {
    try { return JSON.parse(await readFile(path(name), 'utf8')) as T; } catch { return undefined; }
  };
  const writeJson = async (name: string, v: unknown) => { await mkdir(dir, { recursive: true }); await writeFile(path(name), JSON.stringify(v, null, 2)); };
  return {
    dates: async () => {
      try { return (await readdir(dir)).map((f) => f.replace(/\.json$/, '')).filter((n) => DATE.test(n)).sort(); } catch { return []; }
    },
    read: (d) => readJson<DayRecord>(d),
    write: async (d, rec) => { if (!DATE.test(d)) throw new Error(`bad date ${d}`); await writeJson(d, rec); },
    remove: async (d) => { if (DATE.test(d)) await rm(path(d), { force: true }); },
    latest: () => readJson<Board>('latest'),
    publish: (b) => writeJson('latest', b),
    publishHistory: (h) => writeJson('history', h),
    history: () => readJson<History>('history'),
  };
}
