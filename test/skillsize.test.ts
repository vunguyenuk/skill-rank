import { test } from 'node:test';
import assert from 'node:assert/strict';
import { countWords, pickSkillFile, readSkillSizes } from '../src/sources/skillsize.ts';
import type { Fetcher } from '../src/types.ts';

const tree = [
  { path: 'README.md', type: 'blob', size: 10 },
  { path: 'skills/frontend-design/SKILL.md', type: 'blob', size: 4410 },
  { path: 'skills/pdf/SKILL.md', type: 'blob', size: 9000 },
  { path: 'skills/pdf', type: 'tree' },
];

test('độ dài: chọn SKILL.md trong thư mục trùng tên skill', () => {
  assert.equal(pickSkillFile(tree, 'frontend-design')?.path, 'skills/frontend-design/SKILL.md');
  assert.equal(pickSkillFile(tree, 'PDF')?.path, 'skills/pdf/SKILL.md');
});

test('độ dài: kho chỉ có một SKILL.md thì dùng file đó; nhiều file mà không trùng tên thì để trống', () => {
  assert.equal(pickSkillFile([{ path: 'SKILL.md', type: 'blob', size: 5 }], 'anything')?.path, 'SKILL.md');
  assert.equal(pickSkillFile(tree, 'grill-me'), undefined);
});

test('độ dài: đếm chữ theo khoảng trắng', () => {
  assert.equal(countWords('---\nname: x\n---\n\n# Title  here\n'), 7);
  assert.equal(countWords('   '), 0);
});

test('độ dài: đọc cây kho một lần cho nhiều skill cùng kho, đếm chữ từ file thật, lỗi thì bỏ qua', async () => {
  const calls: string[] = [];
  const f: Fetcher = async (url) => {
    calls.push(url);
    if (url.includes('/repos/anthropics/skills/git/trees/')) return Response.json({ tree });
    if (url.includes('/repos/broken/repo/')) return new Response('x', { status: 403 });
    if (url.endsWith('/skills/frontend-design/SKILL.md')) return new Response('one two three four');
    if (url.endsWith('/skills/pdf/SKILL.md')) return new Response('a b');
    return new Response('nf', { status: 404 });
  };
  const out = await readSkillSizes(f, 'tok', [
    { key: 'anthropics/skills#frontend-design', repo: 'anthropics/skills', slug: 'frontend-design' },
    { key: 'anthropics/skills#pdf', repo: 'anthropics/skills', slug: 'pdf' },
    { key: 'broken/repo#x', repo: 'broken/repo', slug: 'x' },
    { key: '~#nogit', slug: 'nogit' },
  ]);
  assert.deepEqual(out.get('anthropics/skills#frontend-design'), { path: 'skills/frontend-design/SKILL.md', words: 4, bytes: 4410 });
  assert.equal(out.get('anthropics/skills#pdf')?.words, 2);
  assert.equal(out.has('broken/repo#x'), false);
  assert.equal(out.has('~#nogit'), false);
  assert.equal(calls.filter((u) => u.includes('/git/trees/')).length, 2, 'mỗi kho chỉ hỏi cây một lần');
});
