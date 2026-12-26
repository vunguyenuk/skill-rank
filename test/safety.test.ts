import { test } from 'node:test';
import assert from 'node:assert/strict';
import { fakeFetch, skillsSh } from './helpers.ts';
import { buildBoard } from '../src/board.ts';
import { runDaily } from '../src/daily.ts';
import { memoryStore } from '../src/store.ts';

const now = new Date('2026-12-22T00:00:00Z');
const names = (b: { skills: { name: string }[] }) => b.skills.map((s) => s.name).sort();

test('lọc an toàn: đủ 3 lần kiểm "pass" thì lên bảng, ghi checked', async () => {
  const b = await buildBoard(fakeFetch(skillsSh(1)), { now, vercelOidcToken: 't', prTop: 0 });
  assert.deepEqual(names(b), ['figma-auto-layout-pro', 'hig-review']);
  assert.ok(b.skills.every((s) => s.safety === 'checked'));
  const a = b.skills[0].audit!;
  assert.equal(a.state, 'audited');
  assert.deepEqual(a.results.map((r) => [r.provider, r.status]), [['Gen Agent Trust Hub', 'pass'], ['Socket', 'pass'], ['Snyk', 'pass']]);
  assert.equal(a.results[0].summary, 'No risky behaviour found.');
  assert.equal(a.results[0].auditedAt, '2026-12-21T09:12:00.000Z');
  assert.equal(a.results[0].riskLevel, 'NONE');
  assert.equal(a.results[1].riskLevel, undefined);
});

test('lọc an toàn: một bên kiểm ghi "warn" thì không lên bảng', async () => {
  const b = await buildBoard(fakeFetch(skillsSh(1, 'skillssh-audit-warn.json')), { now, vercelOidcToken: 't', prTop: 0 });
  assert.equal(b.skills.length, 0);
  assert.equal(b.safety!.droppedFlagged, 2);
});

test('skill chưa ai kiểm (404) mà không có dấu hiệu bơm số: vẫn hiện, ghi unchecked', async () => {
  const routes = skillsSh(1); delete routes['skills/audit/'];
  const b = await buildBoard(fakeFetch(routes), { now, vercelOidcToken: 't', prTop: 0 });
  assert.deepEqual(names(b), ['figma-auto-layout-pro', 'hig-review']);
  assert.ok(b.skills.every((s) => s.safety === 'unchecked'));
  assert.ok(b.skills.every((s) => s.audit?.state === 'not-audited' && s.audit.results.length === 0));
});

test('skill mới chỉ có trên GitHub, chưa có lượt cài: vẫn hiện, chưa đủ số, ghi unchecked', async () => {
  const b = await buildBoard(fakeFetch({ ...skillsSh(1), 'search/repositories': 'github-search.json' }), { now, vercelOidcToken: 't', prTop: 0 });
  const gh = b.skills.filter((s) => s.sources.length === 1 && s.sources[0] === 'github');
  assert.ok(gh.length > 0);
  assert.ok(gh.every((s) => s.safety === 'unchecked' && s.gainBasis === 'none' && s.installs === undefined));
});

test('dòng bơm số (giờ bằng tổng) chưa qua kiểm thì bị bỏ, dòng thường vẫn hiện', async () => {
  const f = fakeFetch({ 'view=hot': 'skillssh-hot-campaign.json', 'view=all-time': 'skillssh-alltime-campaign.json' });
  const b = await buildBoard(f, { now, vercelOidcToken: 't', prTop: 0 });
  assert.deepEqual(names(b), ['figma-auto-layout-pro']);
  assert.equal(b.safety!.droppedPattern, 1);
});

test('kho có 3 skill cùng một tổng (dấu hiệu đợt độc) và chưa qua kiểm thì bị bỏ', async () => {
  const f = fakeFetch({ 'view=hot': 'skillssh-hot-cluster.json', 'view=all-time': 'skillssh-alltime-cluster.json' });
  const b = await buildBoard(f, { now, vercelOidcToken: 't', prTop: 0 });
  assert.deepEqual(names(b), ['figma-auto-layout-pro']);
  assert.equal(b.safety!.droppedPattern, 3);
});

test('vừa giờ bằng tổng vừa cùng tổng trong kho: bỏ dù qua đủ 3 lần kiểm', async () => {
  const f = fakeFetch({ 'skills/audit/': 'skillssh-audit-pass.json', 'view=hot': 'skillssh-hot-cluster.json', 'view=all-time': 'skillssh-alltime-cluster.json' });
  const b = await buildBoard(f, { now, vercelOidcToken: 't', prTop: 0 });
  assert.deepEqual(names(b), ['figma-auto-layout-pro']);
});

test('lọc an toàn bỏ hết: vẫn lưu bảng rỗng để app không giữ bảng cũ', async () => {
  const store = memoryStore();
  await store.publish({ date: '2026-12-21', generatedAt: '', firstDay: true, comparedTo: null, skills: [], missing: [] });
  const b = await runDaily(fakeFetch(skillsSh(1, 'skillssh-audit-warn.json')), store, { now, vercelOidcToken: 't', prTop: 0 });
  assert.equal(b.skills.length, 0);
  assert.equal((await store.latest())!.date, '2026-12-22');
});


test('cảnh báo vẫn được đăng khi skill bị loại khỏi Top 50', async () => {
  const store = memoryStore();
  await runDaily(fakeFetch(skillsSh(1)), store, { now: new Date('2026-12-21T00:00:00Z'), vercelOidcToken: 't', prTop: 0 });
  const key = 'figma-tools/figma-auto-layout-pro#figma-auto-layout-pro';
  const board = await runDaily(fakeFetch({
    'skills/audit/figma-tools/figma-auto-layout-pro/figma-auto-layout-pro': 'skillssh-audit-warn.json',
    ...skillsSh(2),
  }), store, { now, vercelOidcToken: 't', prTop: 0 });
  assert.ok(!board.skills.some((s) => s.key === key));
  const notice = board.safetyNotices!.find((n) => n.key === key)!;
  assert.equal(notice.name, 'figma-auto-layout-pro');
  assert.equal(notice.observedAt, now.toISOString());
  assert.ok(notice.audit.results.some((r) => r.provider === 'Snyk' && r.status === 'warn'));
  assert.deepEqual((await store.latest())!.safetyNotices, board.safetyNotices);
});

test('skill từng lên bảng nhưng rời Top N vẫn được kiểm lại trong ngân sách', async () => {
  const store = memoryStore();
  await runDaily(fakeFetch(skillsSh(1)), store, { now: new Date('2026-12-21T00:00:00Z'), vercelOidcToken: 't', prTop: 0 });
  const fetcher = fakeFetch({
    'skills/audit/figma-tools/figma-auto-layout-pro/figma-auto-layout-pro': 'skillssh-audit-warn.json',
    ...skillsSh(2),
  });
  const board = await runDaily(fetcher, store, { now, vercelOidcToken: 't', prTop: 0, size: 1, maxAudits: 2 });
  assert.deepEqual(names(board), ['hig-review']);
  assert.equal(board.safetyNotices?.[0]?.key, 'figma-tools/figma-auto-layout-pro#figma-auto-layout-pro');
  assert.equal(fetcher.calls.filter((c) => c.url.includes('/audit/')).length, 2);
  assert.equal((await store.read(board.date))?.safetyWatch?.length, 2);
});

test('mất kết quả audit không gỡ cảnh báo; đủ ba pass thật mới gỡ', async () => {
  const store = memoryStore();
  const flagged = await runDaily(fakeFetch(skillsSh(1, 'skillssh-audit-warn.json')), store,
    { now: new Date('2026-12-21T00:00:00Z'), vercelOidcToken: 't', prTop: 0 });
  assert.equal(flagged.safetyNotices?.length, 2);
  // Không có OIDC ngày tiếp theo. Cảnh báo cũ vẫn còn, không cho skill trở lại bảng dưới nhãn unchecked.
  const next = await runDaily(fakeFetch(skillsSh(2)), store, { now, prTop: 0 });
  assert.deepEqual(next.safetyNotices, flagged.safetyNotices);
  assert.ok(!next.skills.some((s) => flagged.safetyNotices!.some((n) => n.key === s.key)));
  // Rerun cùng ngày: kết quả đủ pass mới xoá cảnh báo.
  const clean = await runDaily(fakeFetch(skillsSh(2)), store, { now: new Date('2026-12-22T01:00:00Z'), vercelOidcToken: 't', prTop: 0 });
  assert.deepEqual(clean.safetyNotices, []);
  assert.ok(clean.skills.some((s) => s.name === 'figma-auto-layout-pro' && s.safety === 'checked'));
});

test('ngân sách audit chung không tăng khi recheck skill cũ', async () => {
  const store = memoryStore();
  await runDaily(fakeFetch(skillsSh(1)), store, { now: new Date('2026-12-21T00:00:00Z'), vercelOidcToken: 't', prTop: 0 });
  const fetcher = fakeFetch(skillsSh(2));
  await runDaily(fetcher, store, { now, vercelOidcToken: 't', prTop: 0, size: 1, maxAudits: 1 });
  assert.equal(fetcher.calls.filter((c) => c.url.includes('/audit/')).length, 1);
});
