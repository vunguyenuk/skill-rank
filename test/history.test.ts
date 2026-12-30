import { test } from 'node:test';
import assert from 'node:assert/strict';
import { fakeFetch, SKILLS_DAY1, SKILLS_DAY2 } from './helpers.ts';
import { runDaily } from '../src/daily.ts';
import { memoryStore } from '../src/store.ts';
import { buildHistory } from '../src/history.ts';
import type { Board, BoardSkill } from '../src/board.ts';

const point = (s: BoardSkill) => ({ rank: s.rank, score: s.score, ...(s.installs !== undefined ? { installs: s.installs } : {}), gain: s.gain, gainBasis: s.gainBasis });

const at = (d: string) => new Date(`${d}T00:00:00Z`);
const opts = (d: string) => ({ now: at(d), vercelOidcToken: 'tok', prTop: 0 });

test('lịch sử: ngày đầu chỉ có điểm của hôm nay, đúng số trên bảng', async () => {
  const store = memoryStore();
  const b = await runDaily(fakeFetch({ ...SKILLS_DAY1 }), store, opts('2026-12-21'));
  const h = (await store.history())!;
  assert.equal(h.date, '2026-12-21');
  assert.deepEqual(h.days, ['2026-12-21']);
  for (const s of b.skills) assert.deepEqual(h.skills[s.key], { '2026-12-21': point(s) });
});

test('lịch sử: ngày sau có cả hôm qua; skill mới chỉ có số của hôm nay', async () => {
  const store = memoryStore();
  const b1 = await runDaily(fakeFetch({ ...SKILLS_DAY1 }), store, opts('2026-12-21'));
  const b2 = await runDaily(fakeFetch({ ...SKILLS_DAY2 }), store, opts('2026-12-22'));
  const h = (await store.history())!;
  assert.deepEqual(h.days, ['2026-12-21', '2026-12-22']);
  const hig = b2.skills.find((s) => s.name === 'hig-review')!;
  const higYesterday = b1.skills.find((s) => s.name === 'hig-review')!;
  assert.deepEqual(h.skills[hig.key], {
    '2026-12-21': point(higYesterday),
    '2026-12-22': point(hig),
  });
  const fresh = b2.skills.find((s) => s.isNew)!;
  assert.deepEqual(Object.keys(h.skills[fresh.key]), ['2026-12-22']);
  assert.deepEqual(Object.keys(h.skills).sort(), b2.skills.map((s) => s.key).sort(), 'chỉ skill trên bảng hôm nay');
});

test('lịch sử: bỏ bảng cũ hơn 30 ngày, không lấp ngày trống', () => {
  const mk = (date: string, score: number): Board => ({ date, generatedAt: '', firstDay: false, comparedTo: null, missing: [],
    skills: [{ rank: 1, key: 'a', aliases: ['a2'], name: 'a', url: '', fields: [], gain: 0, gainBasis: 'none', prs7d: 0, prDays7d: 0,
      discussion: 0, mentions: [], sources: [], score, rankChange: null, safety: 'checked', isNew: false }] });
  const old = { ...mk('2026-11-01', 9) };
  const gap = mk('2026-12-10', 2);
  gap.skills[0].key = 'a2'; gap.skills[0].aliases = [];
  const h = buildHistory(mk('2026-12-22', 3), [old, gap]);
  assert.deepEqual(h.days, ['2026-12-10', '2026-12-22']);
  assert.deepEqual(h.skills.a, { '2026-12-10': { rank: 1, score: 2, gain: 0, gainBasis: 'none' }, '2026-12-22': { rank: 1, score: 3, gain: 0, gainBasis: 'none' } }, 'khớp cả khóa phụ');
});

test('lịch sử: lưu lượt cài và mức tăng của từng ngày đúng như bảng ngày đó', () => {
  const b: Board = { date: '2026-12-30', generatedAt: '', firstDay: false, comparedTo: null, missing: [],
    skills: [{ rank: 2, key: 'k', aliases: [], name: 'k', url: '', fields: [], gain: 3733, gainBasis: 'day', installs: 120000, prs7d: 0, prDays7d: 0,
      discussion: 0, mentions: [], sources: [], score: 9.1, rankChange: null, safety: 'checked', isNew: false }] };
  assert.deepEqual(buildHistory(b, []).skills.k, { '2026-12-30': { rank: 2, score: 9.1, installs: 120000, gain: 3733, gainBasis: 'day' } });
});
