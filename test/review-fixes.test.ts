// Các lỗi từ lượt soát lại cuối phần dữ liệu (21/12/2026). Mỗi bài kiểm tra tái hiện một lỗi.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import type { RawSkill, SourceResult } from '../src/types.ts';
import { mergeSkills } from '../src/merge.ts';
import { scoreSkill } from '../src/score.ts';
import { runDaily } from '../src/daily.ts';
import { memoryStore } from '../src/store.ts';
import { fakeFetch, SKILLS_DAY1, SKILLS_DAY2 } from './helpers.ts';

const raw = (source: RawSkill['source'], name: string, repo: string | undefined, metrics: RawSkill['metrics'] = {}): RawSkill =>
  ({ source, name, repo, url: repo ? `https://github.com/${repo}` : `https://x/${name}`, metrics });
const res = (source: RawSkill['source'], skills: RawSkill[]): SourceResult => ({ source, skills, mentions: [] });
const at = (d: string) => new Date(`${d}T00:00:00Z`);
const ok = { ...SKILLS_DAY1 };
const ok2 = { ...SKILLS_DAY2 };

test('R1: mọi nguồn lỗi thì giữ bảng hôm qua cho app, không lưu ngày rỗng', async () => {
  const store = memoryStore();
  await runDaily(fakeFetch(ok), store, { now: at('2026-12-21'), vercelOidcToken: 't', prTop: 0 });
  const empty = await runDaily(fakeFetch({}), store, { now: at('2026-12-22'), vercelOidcToken: 't', prTop: 0 });
  assert.equal(empty.skills.length, 0);
  assert.equal((await store.latest())!.date, '2026-12-21', 'app vẫn thấy bảng hôm qua');
  assert.deepEqual(await store.dates(), ['2026-12-21']);
  const next = await runDaily(fakeFetch(ok2), store, { now: at('2026-12-23'), vercelOidcToken: 't', prTop: 0 });
  assert.equal(next.comparedTo, '2026-12-21');
  assert.ok(next.skills.some((s) => !s.isNew), 'không phải skill nào cũng thành New');
});

test('R2: skills.sh lỗi một ngày thì hôm sau vẫn tính mức tăng từ số gần nhất, chia theo số ngày', async () => {
  const store = memoryStore();
  await runDaily(fakeFetch(ok), store, { now: at('2026-12-21'), vercelOidcToken: 't', prTop: 0 });
  await runDaily(fakeFetch({ 'search/repositories': 'github-search.json' }), store, { now: at('2026-12-22'), vercelOidcToken: 't', prTop: 0 });
  const b = await runDaily(fakeFetch(ok2), store, { now: at('2026-12-23'), vercelOidcToken: 't', prTop: 0 });
  const figma = b.skills.find((s) => s.name === 'figma-auto-layout-pro')!;
  assert.equal(figma.gainBasis, 'day');
  assert.equal(figma.gain, 620, '(9660 - 8420) / 2 ngày');
});

test('R2 (hot-v2): sao không còn tính vào mức tăng, dù cùng hay khác nguồn', () => {
  const [s] = mergeSkills([res('skillsmp', [raw('skillsmp', 'solo', 'o/solo', { stars: 900 })])]);
  assert.equal(scoreSkill(s, { stars: 150, starsFrom: 'github' }).gain, 0);
  assert.equal(scoreSkill(s, { stars: 850, starsFrom: 'skillsmp' }).gain, 0);
});

test('R3: kho một skill giữ được hạng hôm qua dù hôm nay skills.sh mới thấy tên skill', async () => {
  const store = memoryStore();
  await store.write('2026-12-21', {
    board: { date: '2026-12-21', generatedAt: '', firstDay: true, comparedTo: null, missing: [], skills: [
      { rank: 1, key: 'figma-tools/figma-auto-layout-pro#figma-auto-layout-pro', aliases: ['figma-tools/figma-auto-layout-pro#*'], name: 'x', url: '', fields: [],
        gain: 0, gainBasis: 'none', prs7d: 0, prDays7d: 0, discussion: 0, mentions: [], sources: ['github'], score: 0, rankChange: null, isNew: false, safety: 'checked' }] },
    snapshot: { 'figma-tools/figma-auto-layout-pro#*': { installs: 7180, installsAt: '2026-12-21' } },
  });
  const b = await runDaily(fakeFetch(ok), store, { now: at('2026-12-22'), vercelOidcToken: 't', prTop: 0 });
  const figma = b.skills.find((s) => s.name === 'figma-auto-layout-pro')!;
  assert.equal(figma.isNew, false);
  assert.equal(figma.gain, 1240);
});

test('R4: skill có lượt cài riêng thì không nhận sao của cả kho', () => {
  const [s] = mergeSkills([res('skills.sh', [raw('skills.sh', 'brainstorming', 'obra/superpowers', { installs: 900 })]),
    res('github', [raw('github', 'superpowers', 'obra/superpowers', { stars: 20500 })])]);
  const sc = scoreSkill(s, { installs: 800, stars: 20000, starsFrom: 'github' });
  assert.equal(sc.gain, 100);
});

test('R5: bảng hôm qua rỗng thì không đánh New cho mọi skill', async () => {
  const store = memoryStore();
  await store.write('2026-12-21', { board: { date: '2026-12-21', generatedAt: '', firstDay: true, comparedTo: null, skills: [], missing: [] }, snapshot: {} });
  const b = await runDaily(fakeFetch(ok), store, { now: at('2026-12-22'), vercelOidcToken: 't', prTop: 0 });
  assert.equal(b.firstDay, true);
  assert.ok(b.skills.every((s) => !s.isNew && s.rankChange === null));
});

test('R6 (sửa 22/12): skill mới chỉ có số theo giờ thì chưa có mức tăng, không quy ra ngày', () => {
  const [s] = mergeSkills([res('skills.sh', [raw('skills.sh', 'x', 'a/x', { installs: 50, installsHourChange: 12 })])]);
  assert.deepEqual([scoreSkill(s).gain, scoreSkill(s).gainBasis], [0, 'none']);
});
test('R7: tên khác của cùng một skill ở trang danh mục không tạo dòng thứ hai', () => {
  const merged = mergeSkills([res('skills.sh', [raw('skills.sh', 'figma-auto-layout-pro', 'o/figma', { installs: 10 })]),
    res('skillsmp', [raw('skillsmp', 'Figma Auto-Layout', 'o/figma', { stars: 40 })]),
    res('claude-skills-hub', [raw('claude-skills-hub', 'Auto Layout for Figma', 'o/figma')])]);
  assert.equal(merged.length, 1);
  assert.equal(merged[0].repoShared, false);
  assert.deepEqual([...merged[0].sources].sort(), ['claude-skills-hub', 'skills.sh', 'skillsmp']);
});

test('R8: số ngày có PR không vượt quá 7', async () => {
  const { readPrActivity } = await import('../src/sources/prs.ts');
  const act = await readPrActivity(fakeFetch({ 'search/issues': 'github-prs-8days.json' }), undefined, ['o/a'], new Date('2026-12-21T05:00:00Z'));
  assert.equal(act.get('o/a')!.prDays7d, 7);
});
