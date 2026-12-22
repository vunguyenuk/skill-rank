import { test } from 'node:test';
import assert from 'node:assert/strict';
import { fakeFetch, skillsSh } from './helpers.ts';
import { buildBoard } from '../src/board.ts';
import { runDaily } from '../src/daily.ts';
import { memoryStore } from '../src/store.ts';

const now = new Date('2026-12-22T00:00:00Z');

test('lọc an toàn: đủ 3 lần kiểm "pass" thì lên bảng', async () => {
  const b = await buildBoard(fakeFetch(skillsSh(1)), { now, vercelOidcToken: 't', prTop: 0 });
  assert.deepEqual(b.skills.map((s) => s.name).sort(), ['figma-auto-layout-pro', 'hig-review']);
  assert.equal(b.safety!.kept, 2);
});

test('lọc an toàn: một bên kiểm chỉ "warn" thì không lên bảng', async () => {
  const b = await buildBoard(fakeFetch(skillsSh(1, 'skillssh-audit-warn.json')), { now, vercelOidcToken: 't', prTop: 0 });
  assert.equal(b.skills.length, 0);
  assert.equal(b.safety!.droppedNotPass, 2);
});

test('lọc an toàn: chưa bên nào kiểm (404) thì không lên bảng', async () => {
  const routes = skillsSh(1); delete routes['skills/audit/'];
  const b = await buildBoard(fakeFetch(routes), { now, vercelOidcToken: 't', prTop: 0 });
  assert.equal(b.skills.length, 0);
  assert.equal(b.safety!.droppedNotAudited, 2);
});

test('lọc an toàn: dòng nghi bơm số bị bỏ trước khi hỏi trang kiểm', async () => {
  const f = fakeFetch({ 'skills/audit/': 'skillssh-audit-pass.json', 'view=hot': 'skillssh-hot-campaign.json', 'view=all-time': 'skillssh-alltime-campaign.json' });
  const b = await buildBoard(f, { now, vercelOidcToken: 't', prTop: 0 });
  assert.deepEqual(b.skills.map((s) => s.name), ['figma-auto-layout-pro']);
  assert.ok(!f.calls.some((c) => c.url.includes('audit/lucene496')), 'không hỏi trang kiểm cho dòng nghi ngờ');
});

test('lọc an toàn bỏ hết: vẫn lưu bảng rỗng để app không giữ bảng cũ', async () => {
  const store = memoryStore();
  await store.publish({ date: '2026-12-21', generatedAt: '', firstDay: true, comparedTo: null, skills: [], missing: [] });
  const b = await runDaily(fakeFetch(skillsSh(1, 'skillssh-audit-warn.json')), store, { now, vercelOidcToken: 't', prTop: 0 });
  assert.equal(b.skills.length, 0);
  assert.equal((await store.latest())!.date, '2026-12-22');
});
