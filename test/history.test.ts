import { test } from 'node:test';
import assert from 'node:assert/strict';
import { fakeFetch, SKILLS_DAY1, SKILLS_DAY2 } from './helpers.ts';
import { runDaily } from '../src/daily.ts';
import { memoryStore } from '../src/store.ts';
import { buildHistory } from '../src/history.ts';
import type { Board } from '../src/board.ts';

const at = (d: string) => new Date(`${d}T00:00:00Z`);
const opts = (d: string) => ({ now: at(d), vercelOidcToken: 'tok', prTop: 0 });

test('lịch sử: ngày đầu chỉ có điểm của hôm nay, đúng số trên bảng', async () => {
  const store = memoryStore();
  const b = await runDaily(fakeFetch({ ...SKILLS_DAY1 }), store, opts('2026-12-21'));
  const h = (await store.history())!;
  assert.equal(h.date, '2026-12-21');
  assert.deepEqual(h.days, ['2026-12-21']);
  for (const s of b.skills) assert.deepEqual(h.skills[s.key], { '2026-12-21': { rank: s.rank, score: s.score } });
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
    '2026-12-21': { rank: higYesterday.rank, score: higYesterday.score },
    '2026-12-22': { rank: hig.rank, score: hig.score },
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
  assert.deepEqual(h.skills.a, { '2026-12-10': { rank: 1, score: 2 }, '2026-12-22': { rank: 1, score: 3 } }, 'khớp cả khóa phụ');
});
