import { test } from 'node:test';
import assert from 'node:assert/strict';
import { countAuthors, readRepoFacts, skillDir } from '../src/sources/repofacts.ts';
import type { Fetcher } from '../src/types.ts';

test('quick stats: thư mục skill lấy từ đường dẫn SKILL.md', () => {
  assert.equal(skillDir('skills/frontend-design/SKILL.md'), 'skills/frontend-design');
  assert.equal(skillDir('SKILL.md'), '');
});

test('quick stats: đếm tác giả theo tài khoản, không có thì theo email', () => {
  assert.equal(countAuthors([
    { author: { login: 'Ann' } }, { author: { login: 'ann' } },
    { author: null, commit: { author: { email: 'b@x.dev', name: 'B' } } },
    { author: null, commit: { author: { email: 'B@x.dev' } } },
  ]), 2);
});

test('quick stats: fork và giấy phép của kho, commit cuối và người đóng góp của thư mục skill', async () => {
  const calls: string[] = [];
  const f: Fetcher = async (url) => {
    calls.push(url);
    if (url === 'https://api.github.com/repos/anthropics/skills') return Response.json({ forks_count: 24899, license: { spdx_id: 'NOASSERTION' } });
    if (url === 'https://api.github.com/repos/a/b') return Response.json({ forks_count: 3, license: { spdx_id: 'MIT' } });
    if (url.startsWith('https://api.github.com/repos/anthropics/skills/commits')) return Response.json([
      { author: { login: 'x' }, commit: { committer: { date: '2026-09-03T10:00:00Z' } } },
      { author: { login: 'y' }, commit: { committer: { date: '2026-08-01T10:00:00Z' } } },
    ]);
    if (url.startsWith('https://api.github.com/repos/a/b/commits')) return new Response('no', { status: 409 });
    return new Response('nf', { status: 404 });
  };
  const out = await readRepoFacts(f, 'tok', [
    { key: 'anthropics/skills#frontend-design', repo: 'anthropics/skills', path: 'skills/frontend-design/SKILL.md' },
    { key: 'anthropics/skills#pdf', repo: 'anthropics/skills', path: 'skills/pdf/SKILL.md' },
    { key: 'a/b#one', repo: 'a/b', path: 'SKILL.md' },
    { key: 'none', path: 'SKILL.md' },
  ], 2, new Date('2026-12-31T00:00:00Z'));
  assert.deepEqual(out.get('anthropics/skills#frontend-design'), { forks: 24899, lastCommit: '2026-09-03T10:00:00Z', contributors: 2, commits90d: 0 });
  assert.deepEqual(out.get('a/b#one'), { forks: 3, license: 'MIT' });
  assert.equal(out.has('none'), false);
  // Kho đọc một lần cho nhiều skill; commit đọc theo đúng thư mục.
  assert.equal(calls.filter((u) => u === 'https://api.github.com/repos/anthropics/skills').length, 1);
  assert.ok(calls.includes('https://api.github.com/repos/anthropics/skills/commits?per_page=100&path=skills%2Ffrontend-design'));
  assert.ok(calls.includes('https://api.github.com/repos/a/b/commits?per_page=100'));
});

test('quick stats: đủ 100 commit thì ghi là còn nhiều hơn', async () => {
  const many = Array.from({ length: 100 }, (_, i) => ({ author: { login: `u${i % 7}` }, commit: { committer: { date: '2026-12-01T00:00:00Z' } } }));
  const f: Fetcher = async (url) => url.includes('/commits') ? Response.json(many) : Response.json({ forks_count: 1 });
  const out = await readRepoFacts(f, undefined, [{ key: 'k', repo: 'o/r', path: 'x/SKILL.md' }], 4, new Date('2026-12-31T00:00:00Z'));
  // Cả 5 trang (500 commit) đều trong 90 ngày: ghi 500 kèm "còn nhiều hơn", không đoán số thật.
  assert.deepEqual(out.get('k'), { forks: 1, lastCommit: '2026-12-01T00:00:00Z', contributors: 7, contributorsMore: true, commits90d: 500, commits90dMore: true });
});
