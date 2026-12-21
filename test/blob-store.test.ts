import { test } from 'node:test';
import assert from 'node:assert/strict';
import { blobStore, type BlobApi } from '../src/blob-store.ts';
import { runDaily } from '../src/daily.ts';
import { fakeFetch } from './helpers.ts';

/** Kho Blob giả trong bộ nhớ, đủ 3 hàm put, list, del như @vercel/blob. */
function fakeBlob() {
  const files = new Map<string, { url: string; body: string; opts: Record<string, unknown> }>();
  const api: BlobApi = {
    put: async (pathname, body, opts) => {
      const url = `https://store.public.blob.vercel-storage.com/${pathname}`;
      files.set(pathname, { url, body: String(body), opts: { ...opts } });
      return { url, pathname };
    },
    list: async ({ prefix, cursor } = {}) => {
      const all = [...files.entries()].filter(([p]) => !prefix || p.startsWith(prefix)).map(([pathname, f]) => ({ pathname, url: f.url }));
      const start = cursor ? Number(cursor) : 0;
      const page = all.slice(start, start + 2);
      return { blobs: page, hasMore: start + 2 < all.length, cursor: String(start + 2) };
    },
    del: async (urls) => { for (const u of [urls].flat()) for (const [p, f] of files) if (f.url === u) files.delete(p); },
  };
  const read = (async (url: string) => {
    const f = [...files.values()].find((x) => x.url === url.split('?')[0]);
    return f ? new Response(f.body) : new Response('nope', { status: 404 });
  }) as typeof fetch;
  return { api, read, files };
}

const day1 = () => fakeFetch({ 'skills.sh/api/v1/skills': 'skillssh-hot.json' });
const day2 = () => fakeFetch({ 'skills.sh/api/v1/skills': 'skillssh-hot-day2.json' });

test('Blob: lưu từng ngày vào days/, bảng cho app ở latest.json, công khai, không thêm đuôi ngẫu nhiên', async () => {
  const b = fakeBlob();
  const store = blobStore(b.api, b.read);
  await runDaily(day1(), store, { now: new Date('2026-12-21T00:00:00Z'), vercelOidcToken: 't', prTop: 0 });
  assert.deepEqual([...b.files.keys()].sort(), ['days/2026-12-21.json', 'latest.json']);
  const latest = b.files.get('latest.json')!;
  assert.equal(latest.opts.access, 'public');
  assert.equal(latest.opts.addRandomSuffix, false);
  assert.equal(latest.opts.allowOverwrite, true);
  assert.equal(latest.opts.contentType, 'application/json');
  assert.equal(latest.opts.cacheControlMaxAge, 300, 'app thấy bảng mới trong vòng 5 phút');
});

test('Blob: ngày sau đọc lại bảng hôm qua để so hạng, kể cả khi danh sách có nhiều trang', async () => {
  const b = fakeBlob();
  const store = blobStore(b.api, b.read);
  await store.write('2026-12-18', { board: { date: '2026-12-18', generatedAt: '', firstDay: true, comparedTo: null, skills: [], missing: [] }, snapshot: {} });
  await runDaily(day1(), store, { now: new Date('2026-12-21T00:00:00Z'), vercelOidcToken: 't', prTop: 0 });
  const board = await runDaily(day2(), store, { now: new Date('2026-12-22T00:00:00Z'), vercelOidcToken: 't', prTop: 0 });
  assert.deepEqual(await store.dates(), ['2026-12-18', '2026-12-21', '2026-12-22']);
  assert.equal(board.comparedTo, '2026-12-21');
  assert.equal(board.skills.find((s) => s.name === 'hig-review')!.rankChange, 1);
  assert.equal((await store.latest())!.date, '2026-12-22');
});

test('Blob: xóa bảng cũ hơn 30 ngày', async () => {
  const b = fakeBlob();
  const store = blobStore(b.api, b.read);
  await store.write('2026-11-01', { board: { date: '2026-11-01', generatedAt: '', firstDay: true, comparedTo: null, skills: [], missing: [] }, snapshot: {} });
  await runDaily(day1(), store, { now: new Date('2026-12-21T00:00:00Z'), vercelOidcToken: 't', prTop: 0 });
  assert.ok(!b.files.has('days/2026-11-01.json'));
});

test('Blob: đọc ngày không có thì trả về rỗng, không lỗi', async () => {
  const b = fakeBlob();
  assert.equal(await blobStore(b.api, b.read).read('2026-01-01'), undefined);
  assert.equal(await blobStore(b.api, b.read).latest(), undefined);
});
