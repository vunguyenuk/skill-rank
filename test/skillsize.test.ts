import { test } from 'node:test';
import assert from 'node:assert/strict';
import { SIGNAL_KINDS } from '../src/sources/signals.ts';
import { fingerprintOf, countScriptFiles, countShellCommands, countWords, pickSkillFile, readFrontmatter, readFrontmatterDescription, readSkillFileFacts, readSkillSizes } from '../src/sources/skillsize.ts';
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
  assert.deepEqual(out.get('anthropics/skills#frontend-design'), { path: 'skills/frontend-design/SKILL.md', words: 4, bytes: 4410, text: 'one two three four',
    fingerprint: fingerprintOf('one two three four'),
    signals: { checked: [...SIGNAL_KINDS], counts: {}, hits: [], files: ['skills/frontend-design/SKILL.md'] },
    file: { compatibility: null, license: null, allowedTools: [], shellCommands: 0, scriptFiles: 0 } });
  assert.equal(out.get('anthropics/skills#pdf')?.words, 2);
  assert.equal(out.has('broken/repo#x'), false);
  assert.equal(out.has('~#nogit'), false);
  assert.equal(calls.filter((u) => u.includes('/git/trees/')).length, 2, 'mỗi kho chỉ hỏi cây một lần');
});

test('mô tả: lấy description của chính skill từ phần đầu SKILL.md', () => {
  assert.equal(readFrontmatterDescription('---\nname: remotion-create\ndescription: Create a new Remotion video\n---\n# Body'), 'Create a new Remotion video');
  assert.equal(readFrontmatterDescription('---\nname: x\ndescription: "Use when: the user says \\"hi\\""\n---\n'), 'Use when: the user says "hi"');
  assert.equal(readFrontmatterDescription("---\ndescription: 'It''s quoted'\n---\n"), "It's quoted");
  assert.equal(readFrontmatterDescription('---\nname: x\ndescription: >\n  Folded text\n  on two lines\nlicense: MIT\n---\n'), 'Folded text on two lines');
  assert.equal(readFrontmatterDescription('---\ndescription: A long line\n  that wraps\nname: y\n---\n'), 'A long line that wraps');
});

test('mô tả: không có phần đầu hoặc không có description thì để trống, không lấy chữ khác', () => {
  assert.equal(readFrontmatterDescription('# Title\ndescription: not frontmatter'), undefined);
  assert.equal(readFrontmatterDescription('---\nname: x\n---\nSome body text'), undefined);
  assert.equal(readFrontmatterDescription('---\ndescription:\n---\n'), undefined);
});

test('mô tả: đọc kèm khi đo độ dài', async () => {
  const f: Fetcher = async (url) => {
    if (url.includes('/git/trees/')) return Response.json({ tree: [{ path: 'skills/demo/SKILL.md', type: 'blob', size: 40 }] });
    return new Response('---\nname: demo\ndescription: Do the demo thing\n---\nbody');
  };
  const out = await readSkillSizes(f, undefined, [{ key: 'o/r#demo', repo: 'o/r', slug: 'demo' }]);
  assert.equal(out.get('o/r#demo')?.description, 'Do the demo thing');
});

test('phần đầu: đọc compatibility, license, allowed-tools đúng chữ tác giả', () => {
  const md = ['---', 'name: pdf', 'description: Work with PDFs', 'license: Proprietary. LICENSE.txt has complete terms',
    'compatibility: Requires Python 3.10+ and network access', 'allowed-tools:', '  - Bash', '  - Read', '---', 'body'].join('\n');
  const front = readFrontmatter(md);
  assert.equal(front.get('license'), 'Proprietary. LICENSE.txt has complete terms');
  assert.deepEqual(front.get('allowed-tools'), ['Bash', 'Read']);
  const facts = readSkillFileFacts(md, [], 'skills/pdf/SKILL.md');
  assert.equal(facts.compatibility, 'Requires Python 3.10+ and network access');
  assert.deepEqual(facts.allowedTools, ['Bash', 'Read']);
  assert.deepEqual(readSkillFileFacts('---\nallowed-tools: Read, Grep, Glob\n---\n', [], 'SKILL.md').allowedTools, ['Read', 'Grep', 'Glob']);
  assert.deepEqual(readSkillFileFacts('---\nallowed-tools: [Bash, "Write"]\n---\n', [], 'SKILL.md').allowedTools, ['Bash', 'Write']);
  assert.equal(readSkillFileFacts('# no front', [], 'SKILL.md').compatibility, null);
});

test('lệnh terminal: đếm dòng trong khối bash, nối dòng có \\, và lệnh npm/npx/curl/pip/sudo ở chỗ khác', () => {
  const md = [
    '# Use', 'Run `npx remotion render` then read on.', 'We use npm a lot in prose (not counted).',
    '```bash', '# comment', 'npm install', 'python3 build.py \\', '  --out dist', '', 'ls', '```',
    '```', 'curl -s https://example.com', 'echo hi', '```',
    '```ts', 'const x = 1', '```',
  ].join('\n');
  assert.equal(countShellCommands(md), 5);
  assert.equal(countShellCommands('no code here'), 0);
});

test('file script: đếm .sh .py .js .ts trong thư mục của skill', () => {
  const tree = [
    { path: 'skills/pdf/SKILL.md', type: 'blob' }, { path: 'skills/pdf/scripts/fill.py', type: 'blob' },
    { path: 'skills/pdf/scripts/run.sh', type: 'blob' }, { path: 'skills/pdf/ref.md', type: 'blob' },
    { path: 'skills/other/x.py', type: 'blob' }, { path: 'skills/pdf/node_modules/a/i.js', type: 'blob' },
  ];
  assert.equal(countScriptFiles(tree, 'skills/pdf/SKILL.md'), 2);
});
