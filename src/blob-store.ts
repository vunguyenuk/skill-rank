// Bước A5 · nơi lưu trên mạng: Vercel Blob (kho công khai, cùng tài khoản Vercel, không cần mã riêng).
// days/<ngày>.json: bảng + số liệu của ngày (chỉ là số công khai: lượt cài, sao). latest.json: bảng cho app tải.
// history.json: điểm và hạng mỗi ngày của skill trên bảng hôm nay, 30 ngày, cho biểu đồ của app.
// Nhận các hàm put/list/del của @vercel/blob từ ngoài vào để kiểm tra được mà không cần mạng.
import type { Board } from './board.ts';
import type { BoardStore, DayRecord } from './store.ts';
import type { History } from './history.ts';

export interface PutOpts { access: 'public'; addRandomSuffix: boolean; allowOverwrite: boolean; contentType: string; cacheControlMaxAge: number }

export interface BlobApi {
  put(pathname: string, body: string, opts: PutOpts): Promise<{ url: string; pathname: string }>;
  list(opts?: { prefix?: string; cursor?: string }): Promise<{ blobs: { pathname: string; url: string }[]; hasMore: boolean; cursor?: string }>;
  del(urls: string | string[]): Promise<void>;
}

const DATE = /^\d{4}-\d{2}-\d{2}$/;
const DAYS = 'days/';
const LATEST = 'latest.json';
const HISTORY = 'history.json';

export function blobStore(api: BlobApi, read: typeof fetch = fetch): BoardStore {
  const all = async (prefix: string) => {
    const out: { pathname: string; url: string }[] = [];
    let cursor: string | undefined;
    do {
      const page = await api.list({ prefix, cursor });
      out.push(...page.blobs);
      cursor = page.hasMore ? page.cursor : undefined;
    } while (cursor);
    return out;
  };
  const find = async (pathname: string) => (await all(pathname)).find((b) => b.pathname === pathname);
  const getJson = async <T>(pathname: string): Promise<T | undefined> => {
    const hit = await find(pathname);
    if (!hit) return undefined;
    // Đọc thẳng, không lấy bản lưu tạm, để luôn thấy bản vừa ghi.
    const res = await read(`${hit.url}?v=${Date.now()}`, { cache: 'no-store' });
    return res.ok ? ((await res.json()) as T) : undefined;
  };
  const putJson = (pathname: string, v: unknown, cacheControlMaxAge: number) =>
    api.put(pathname, JSON.stringify(v), { access: 'public', addRandomSuffix: false, allowOverwrite: true, contentType: 'application/json', cacheControlMaxAge });

  return {
    dates: async () => (await all(DAYS)).map((b) => b.pathname.slice(DAYS.length).replace(/\.json$/, '')).filter((d) => DATE.test(d)).sort(),
    read: (d) => getJson<DayRecord>(`${DAYS}${d}.json`),
    write: async (d, rec) => { if (!DATE.test(d)) throw new Error(`bad date ${d}`); await putJson(`${DAYS}${d}.json`, rec, 60); },
    remove: async (d) => { const hit = await find(`${DAYS}${d}.json`); if (hit) await api.del(hit.url); },
    latest: () => getJson<Board>(LATEST),
    publish: async (b) => { await putJson(LATEST, b, 300); },
    publishHistory: async (h) => { await putJson(HISTORY, h, 300); },
    history: () => getJson<History>(HISTORY),
  };
}

/** Một tệp JSON nhỏ trong cùng kho Blob (ví dụ cache/aiuxplayground.json), để nguồn nhớ trang đã đọc giữa các ngày. */
/** strict: tệp có mà đọc lỗi thì báo lỗi (thay vì coi như chưa có), để sổ chỉ-thêm không bị ghi đè bằng sổ rỗng. */
export function blobJson<T>(api: BlobApi, pathname: string, read: typeof fetch = fetch, strict = false): { read(): Promise<T | undefined>; write(v: T): Promise<void> } {
  return {
    read: async () => {
      const hit = (await api.list({ prefix: pathname })).blobs.find((b) => b.pathname === pathname);
      if (!hit) return undefined;
      const res = await read(`${hit.url}?v=${Date.now()}`, { cache: 'no-store' });
      if (!res.ok) { if (strict) throw new Error(`HTTP ${res.status} for ${pathname}`); return undefined; }
      return (await res.json()) as T;
    },
    write: async (v) => {
      await api.put(pathname, JSON.stringify(v), { access: 'public', addRandomSuffix: false, allowOverwrite: true, contentType: 'application/json', cacheControlMaxAge: 60 });
    },
  };
}
