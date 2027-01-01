import { test } from 'node:test';
import assert from 'node:assert/strict';
import type { Mention, RawSkill, SourceResult } from '../src/types.ts';
import { mergeSkills, slugOf } from '../src/merge.ts';
import { tagFields } from '../src/fields.ts';
import { rankSkills, scoreSkill } from '../src/score.ts';
import { readPrActivity } from '../src/sources/prs.ts';
import { buildBoard, boardDate } from '../src/board.ts';
import { fakeFetch, SKILLS_DAY1, SKILLS_DAY2 } from './helpers.ts';

const raw = (source: RawSkill['source'], name: string, repo: string | undefined, metrics: RawSkill['metrics'] = {}, description?: string): RawSkill =>
  ({ source, name, repo, url: repo ? `https://github.com/${repo}` : `https://example.com/${name}`, description, metrics });
const res = (source: RawSkill['source'], skills: RawSkill[], mentions: Mention[] = []): SourceResult => ({ source, skills, mentions });

test('gộp: một skill có ở 3 nguồn chỉ còn một dòng, giữ số của từng nguồn', () => {
  const merged = mergeSkills([
    res('skills.sh', [raw('skills.sh', 'figma-auto-layout-pro', 'figma-tools/figma-auto-layout-pro', { installs: 8420, installsHourChange: 52 }, 'Turns frames into auto layout')]),
    res('github', [raw('github', 'figma-auto-layout-pro', 'figma-tools/figma-auto-layout-pro', { stars: 900 })]),
    res('awesome-list', [raw('awesome-list', 'Figma Auto Layout Pro', 'Figma-Tools/figma-auto-layout-pro')]),
    res('skillsmp', [raw('skillsmp', 'figma-auto-layout-pro', undefined, { stars: 880 })]),
  ]);
  assert.equal(merged.length, 1);
  const s = merged[0];
  assert.deepEqual([...s.sources].sort(), ['awesome-list', 'github', 'skills.sh', 'skillsmp']);
  assert.equal(s.installs, 8420);
  assert.equal(s.stars, 900, 'lấy số sao của chính GitHub trước');
  assert.equal(s.repo, 'figma-tools/figma-auto-layout-pro');
  assert.equal(s.url, 'https://github.com/figma-tools/figma-auto-layout-pro', 'mở trang gốc trên GitHub');
});

test('gộp: kho chứa nhiều skill thì mỗi skill một dòng, không tạo thêm dòng cho cả kho', () => {
  const merged = mergeSkills([
    res('anthropic', [raw('anthropic', 'pdf', 'anthropics/skills'), raw('anthropic', 'frontend-design', 'anthropics/skills')]),
    res('skills.sh', [raw('skills.sh', 'frontend-design', 'anthropics/skills', { installs: 500 })]),
    res('github', [raw('github', 'skills', 'anthropics/skills', { stars: 40000 })]),
  ]);
  assert.deepEqual(merged.map((s) => s.slug).sort(), ['frontend-design', 'pdf']);
  assert.ok(merged.every((s) => s.repoShared));
  assert.equal(merged.find((s) => s.slug === 'frontend-design')!.installs, 500);
});

test('gộp: hai skill cùng tên ở hai kho khác nhau vẫn là hai dòng', () => {
  const merged = mergeSkills([res('skills.sh', [raw('skills.sh', 'code-review', 'a/x'), raw('skills.sh', 'code-review', 'b/y')])]);
  assert.equal(merged.length, 2);
  assert.equal(slugOf('  Code Review!! '), 'code-review');
});

test('gộp: bài thảo luận nhắc tới kho được tính cho skill của kho đó', () => {
  const m: Mention = { source: 'hackernews', url: 'https://news.ycombinator.com/item?id=1', title: 'Show HN: auto layout skill',
    points: 40, comments: 10, repos: ['figma-tools/figma-auto-layout-pro'], createdAt: '2026-12-21T00:00:00Z' };
  const merged = mergeSkills([res('skills.sh', [raw('skills.sh', 'figma-auto-layout-pro', 'figma-tools/figma-auto-layout-pro')]), res('hackernews', [], [m])]);
  assert.equal(merged[0].mentions.length, 1);
});

test('ngành: skill về Figma được gắn Design; một skill có thể có hai ngành', () => {
  assert.deepEqual(tagFields('figma-auto-layout-pro', 'Turns hand-drawn frames into auto layout'), ['Design']);
  assert.deepEqual(tagFields('a11y-contrast-check', 'Flags text and color pairs with low contrast'), ['Design']);
  assert.deepEqual(tagFields('sql-explainer', 'Explains SQL queries on your warehouse'), ['Data']);
  assert.deepEqual(tagFields('ux-copy-polish', 'Rewrites button and error text'), ['Design', 'Writing']);
  assert.deepEqual(tagFields('git-commit-helper', 'Writes commit messages from the diff'), ['Engineering', 'Writing']);
  assert.deepEqual(tagFields('prd-writer', 'Drafts a product requirements doc'), ['Product', 'Writing']);
  assert.deepEqual(tagFields('weather', 'Shows the weather'), []);
  assert.deepEqual(tagFields('build-ui', ''), ['Design'], '"ui" là một từ riêng');
  assert.deepEqual(tagFields('guide', 'A building guide'), [], 'không bắt "ui" nằm giữa từ');
});

test('điểm: skill tăng nhiều hơn đứng trên', () => {
  const merged = mergeSkills([res('skills.sh', [
    raw('skills.sh', 'slow', 'a/slow', { installs: 1100 }), raw('skills.sh', 'fast', 'a/fast', { installs: 3000 }), raw('skills.sh', 'mid', 'a/mid', { installs: 700 })])]);
  const previous = { 'a/slow#slow': { installs: 1000 }, 'a/fast#fast': { installs: 1800 }, 'a/mid#mid': { installs: 400 } };
  const ranked = rankSkills(merged, { previous });
  assert.deepEqual(ranked.map((r) => r.slug), ['fast', 'mid', 'slow']);
  assert.deepEqual(ranked.map((r) => r.gain), [1200, 300, 100]);
  assert.ok(ranked.every((r) => r.gainBasis === 'day'));
});

test('điểm: ngày đầu chưa có bảng hôm qua thì không có mức tăng, không nhân số theo giờ lên', () => {
  const [s] = mergeSkills([res('skills.sh', [raw('skills.sh', 'x', 'a/x', { installs: 50, installsHour: 12, installsHourChange: 12 })])]);
  assert.equal(scoreSkill(s).gain, 0);
  assert.equal(scoreSkill(s).gainBasis, 'none');
});
test('điểm: sao mới chỉ cộng khi kho có một skill', () => {
  const single = mergeSkills([res('github', [raw('github', 'solo', 'o/solo', { stars: 150 })])])[0];
  assert.equal(scoreSkill(single, { stars: 100 }).gain, 50);
  const shared = mergeSkills([res('anthropic', [raw('anthropic', 'pdf', 'anthropics/skills'), raw('anthropic', 'docx', 'anthropics/skills')]),
    res('github', [raw('github', 'skills', 'anthropics/skills', { stars: 40500 })])])[0];
  assert.equal(scoreSkill(shared, { stars: 40000 }).gain, 0);
});

test('điểm: thảo luận và PR đều đặn đẩy skill lên khi mức tăng bằng nhau', () => {
  const m: Mention = { source: 'stackoverflow', url: 'u', title: 't', points: 3, comments: 2, repos: ['a/talked'], createdAt: '' };
  const merged = mergeSkills([res('skills.sh', [raw('skills.sh', 'quiet', 'a/quiet', { installs: 200 }), raw('skills.sh', 'talked', 'a/talked', { installs: 200 }),
    raw('skills.sh', 'busy', 'a/busy', { installs: 200 })]), res('stackoverflow', [], [m])]);
  const previous = { 'a/quiet#quiet': { installs: 100 }, 'a/talked#talked': { installs: 100 }, 'a/busy#busy': { installs: 100 } };
  const ranked = rankSkills(merged, { previous, prActivity: new Map([['a/busy', { prs7d: 9, prDays7d: 7 }]]) });
  assert.equal(ranked[2].slug, 'quiet');
  assert.equal(ranked.find((r) => r.slug === 'talked')!.discussion, 1 + 3 + 2 * 2);
});

test('PR: đếm số PR và số ngày có PR trong 7 ngày', async () => {
  const f = fakeFetch({ 'search/issues': 'github-prs.json' });
  const act = await readPrActivity(f, 'gh', ['o/a'], new Date('2026-12-21T05:00:00Z'));
  assert.deepEqual(act.get('o/a'), { prs7d: 5, prDays7d: 4 });
  assert.match(decodeURIComponent(f.calls[0].url), /repo:o\/a is:pr created:>=2026-12-14/);
  assert.equal(f.calls[0].headers.authorization, 'Bearer gh');
});

test('PR: kho lỗi thì bỏ qua kho đó, không hỏng cả bảng', async () => {
  const f = fakeFetch({ 'search/issues': 500 });
  const act = await readPrActivity(f, undefined, ['o/a'], new Date('2026-12-21T05:00:00Z'));
  assert.equal(act.size, 0);
});

test('bảng: ngày theo giờ Việt Nam', () => {
  assert.equal(boardDate(new Date('2026-12-21T17:30:00Z')), '2026-12-22');
  assert.equal(boardDate(new Date('2026-12-21T16:59:00Z')), '2026-12-21');
});

test('bảng: chạy đủ từ đầu tới cuối, có nguồn thiếu, chỉ hỏi PR cho các skill đầu bảng', async () => {
  const f = fakeFetch({ ...SKILLS_DAY1, 'search/repositories': 'github-search.json', 'search/issues': 'github-prs.json' });
  const board = await buildBoard(f, { now: new Date('2026-12-21T00:00:00Z'), vercelOidcToken: 'tok', githubToken: 'gh', prTop: 3 });
  assert.equal(board.date, '2026-12-21');
  assert.equal(board.firstDay, true);
  // Ngày đầu chưa ai có mức tăng (không đoán từ số theo giờ), nên thứ tự theo các số khác; chỉ cần skill có mặt và đúng ngành.
  const figma = board.skills.find((s) => s.name === 'figma-auto-layout-pro')!;
  assert.deepEqual(figma.fields, ['Design']);
  assert.equal(board.skills[0].rank, 1);
  assert.ok(board.skills.length <= 50);
  assert.ok(board.missing.some((m) => m.source === 'hackernews'));
  assert.ok(f.calls.filter((c) => c.url.includes('search/issues')).length <= 3);
  assert.equal(new Set(board.skills.map((s) => s.key)).size, board.skills.length, 'không có dòng trùng');
  assert.ok(board.skills.every((s) => (s.mentionCount ?? 0) >= s.mentions.length && s.mentions.length <= 3), 'mentionCount là tổng, mentions giữ tối đa 3');
  // Không có ANTHROPIC_API_KEY: không có số token nào, ghi rõ vào missing; nguyên văn SKILL.md không lên bảng.
  assert.ok(board.missing.some((m) => m.source === 'anthropic-count-tokens' && /missing ANTHROPIC_API_KEY/.test(m.error)));
  assert.equal(board.tokenModel, undefined);
  assert.ok(board.skills.every((s) => s.skillMdTokens === undefined && s.descriptionTokens === undefined));
  assert.ok(board.skills.every((s) => !s.size || !('text' in s.size) && !('frontName' in s.size)), 'size chỉ giữ path, words, bytes');
});

test('bảng: ngày sau dùng số của bảng hôm qua để tính mức tăng 24 giờ', async () => {
  const f = fakeFetch({ ...SKILLS_DAY1 });
  const board = await buildBoard(f, { now: new Date('2026-12-21T00:00:00Z'), vercelOidcToken: 'tok', prTop: 0,
    previous: { 'figma-tools/figma-auto-layout-pro#figma-auto-layout-pro': { installs: 7180 } } });
  const s = board.skills.find((x) => x.name === 'figma-auto-layout-pro')!;
  assert.equal(s.gain, 1240);
  assert.equal(s.gainBasis, 'day');
  assert.equal(board.firstDay, false);
});

test('điểm: bằng điểm thì kho nhiều sao đứng trên (ngày đầu chưa có mức tăng)', () => {
  const merged = mergeSkills([res('github', [raw('github', 'aaa', 'o/aaa', { stars: 10 }), raw('github', 'zzz', 'o/zzz', { stars: 5000 })])]);
  assert.deepEqual(rankSkills(merged).map((r) => r.slug), ['zzz', 'aaa']);
});

test('gộp: tên kiểu "owner/repo" trong danh sách awesome chỉ giữ phần tên', () => {
  const [s] = mergeSkills([res('awesome-list', [raw('awesome-list', '0design/unslop-skill', '0design/unslop-skill')])]);
  assert.equal(s.name, 'unslop-skill');
  const [g] = mergeSkills([res('awesome-list', [raw('awesome-list', 'Unslop', 'o/unslop-skill')]), res('github', [raw('github', 'unslop-skill', 'o/unslop-skill', { stars: 3 })])]);
  assert.equal(g.name, 'unslop-skill', 'cả kho thì lấy tên của GitHub trước');
});

test('bảng (sửa 22/12): skill mới chưa có số liệu nào vẫn lên bảng, ghi chưa kiểm và chưa đủ số', async () => {
  const f = fakeFetch({ 'raw.githubusercontent.com': 'awesome-readme.md' });
  const board = await buildBoard(f, { now: new Date('2026-12-21T00:00:00Z'), prTop: 0 });
  assert.ok(board.skills.length > 0);
  assert.ok(board.skills.every((s) => s.safety === 'unchecked' && s.gainBasis === 'none'));
});
