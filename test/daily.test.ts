import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, readdirSync, readFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fakeFetch } from './helpers.ts';
import { runDaily } from '../src/daily.ts';
import { memoryStore, fileStore, type DayRecord } from '../src/store.ts';
import { boardDate, type Board } from '../src/board.ts';

const day1 = () => fakeFetch({ 'skills.sh/api/v1/skills': 'skillssh-hot.json' });
const day2 = () => fakeFetch({ 'skills.sh/api/v1/skills': 'skillssh-hot-day2.json' });
const at = (d: string) => new Date(`${d}T00:00:00Z`); // 7:00 giờ Việt Nam
const opts = (d: string) => ({ now: at(d), vercelOidcToken: 'tok', prTop: 0 });
const row = (b: Board, name: string) => b.skills.find((s) => s.name === name)!;

test('ngày đầu: chưa có gì để so, lưu bảng và bản "mới nhất"', async () => {
  const store = memoryStore();
  const b = await runDaily(day1(), store, opts('2026-12-21'));
  assert.equal(b.firstDay, true);
  assert.equal(b.comparedTo, null);
  assert.ok(b.skills.every((s) => s.rankChange === null && s.isNew === false));
  assert.deepEqual(await store.dates(), ['2026-12-21']);
  assert.equal((await store.latest())!.date, '2026-12-21');
});

test('ngày sau: mức tăng 24 giờ theo bảng hôm qua, có lên xuống và New', async () => {
  const store = memoryStore();
  await runDaily(day1(), store, opts('2026-12-21'));
  const b = await runDaily(day2(), store, opts('2026-12-22'));
  assert.equal(b.firstDay, false);
  assert.equal(b.comparedTo, '2026-12-21');
  const hig = row(b, 'hig-review'), figma = row(b, 'figma-auto-layout-pro'), copy = row(b, 'ux-copy-polish');
  assert.deepEqual([hig.gain, figma.gain], [1690, 1240]);
  assert.deepEqual([hig.rank, hig.rankChange, hig.isNew], [1, 1, false], 'hạng 2 lên hạng 1: lên 1');
  assert.deepEqual([figma.rank, figma.rankChange], [2, -1]);
  assert.deepEqual([copy.isNew, copy.rankChange], [true, null]);
  assert.equal(copy.gainBasis, 'hour', 'skill mới chưa có số hôm qua thì dùng mức đổi theo giờ');
});

test('lỡ một ngày: so với ngày gần nhất, chia mức tăng theo số ngày', async () => {
  const store = memoryStore();
  await runDaily(day1(), store, opts('2026-12-21'));
  const b = await runDaily(day2(), store, opts('2026-12-23'));
  assert.equal(b.comparedTo, '2026-12-21');
  assert.equal(row(b, 'figma-auto-layout-pro').gain, 620);
});

test('bảng cũ hơn 7 ngày thì không so nữa, coi như ngày đầu', async () => {
  const store = memoryStore();
  await runDaily(day1(), store, opts('2026-12-01'));
  const b = await runDaily(day2(), store, opts('2026-12-21'));
  assert.equal(b.firstDay, true);
  assert.equal(b.comparedTo, null);
});

test('chạy lại trong ngày: ghi đè bảng hôm nay, vẫn so với hôm qua', async () => {
  const store = memoryStore();
  await runDaily(day1(), store, opts('2026-12-21'));
  await runDaily(day2(), store, opts('2026-12-22'));
  const b = await runDaily(day2(), store, { ...opts('2026-12-22'), now: new Date('2026-12-22T03:00:00Z') });
  assert.equal(b.comparedTo, '2026-12-21');
  assert.deepEqual(await store.dates(), ['2026-12-21', '2026-12-22']);
});

test('chỉ giữ 30 ngày', async () => {
  const store = memoryStore();
  const old: DayRecord = { board: { date: '', generatedAt: '', firstDay: true, comparedTo: null, skills: [], missing: [] }, snapshot: {} };
  for (let i = 0; i < 35; i++) {
    const d = boardDate(new Date(Date.UTC(2026, 10, 10 + i)));
    await store.write(d, { ...old, board: { ...old.board, date: d } });
  }
  await runDaily(day1(), store, opts('2026-12-21'));
  const dates = await store.dates();
  // Đã lưu 10/11 tới 14/12, chạy ngày 21/12: còn 22/11 tới 14/12 (23 ngày) cộng hôm nay.
  assert.equal(dates.length, 24);
  assert.equal(dates.at(-1), '2026-12-21');
  assert.equal(dates[0], '2026-11-22', '30 ngày tính cả hôm nay: 22/11 tới 21/12');
  assert.ok(!dates.includes('2026-11-21'));
});

test('lưu số liệu của mọi skill, không chỉ các skill lên bảng, để mai tính mức tăng', async () => {
  const store = memoryStore();
  await runDaily(day1(), store, { ...opts('2026-12-21'), size: 1 });
  const rec = (await store.read('2026-12-21'))!;
  assert.equal(rec.board.skills.length, 1);
  assert.deepEqual(rec.snapshot['apple-kit/hig-review#hig-review'], { installs: 2310, installsAt: '2026-12-21' });
});

test('ghi lại nguồn thiếu của ngày vào bảng đã lưu', async () => {
  const store = memoryStore();
  await runDaily(day1(), store, opts('2026-12-21'));
  const rec = (await store.read('2026-12-21'))!;
  assert.ok(rec.board.missing.some((m) => m.source === 'hackernews'));
  assert.ok(!rec.board.missing.some((m) => m.source === 'skills.sh'));
});

test('lưu ra thư mục: mỗi ngày một file, thêm latest.json cho app tải', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'skillrank-'));
  const store = fileStore(dir);
  await runDaily(day1(), store, opts('2026-12-21'));
  await runDaily(day2(), store, opts('2026-12-22'));
  assert.deepEqual(readdirSync(dir).sort(), ['2026-12-21.json', '2026-12-22.json', 'latest.json']);
  const latest = JSON.parse(readFileSync(join(dir, 'latest.json'), 'utf8')) as Board;
  assert.equal(latest.date, '2026-12-22');
  assert.equal('snapshot' in latest, false, 'file của app chỉ có bảng, không có số liệu nội bộ');
  assert.deepEqual(await store.dates(), ['2026-12-21', '2026-12-22']);
});
