import { test } from 'node:test';
import assert from 'node:assert/strict';
import { fakeFetch, fixture, SKILLS_DAY1, SKILLS_DAY2 } from './helpers.ts';
import { readSkillsSh } from '../src/sources/skillssh.ts';
import { readGitHub, SKILL_TOPICS } from '../src/sources/github.ts';
import { parseMarkdownList, readAwesomeLists, readAnthropic } from '../src/sources/lists.ts';
import { readHackerNews, readStackOverflow } from '../src/sources/discussions.ts';
import { readSkillsMp, readClaudeSkillsHub, readClaudeMarketplaces } from '../src/sources/directories.ts';
import { collectAll } from '../src/collect.ts';

test('skills.sh: tổng lượt cài lấy ở All Time, lượt cài trong giờ lấy ở Hot, bỏ bản sao, gửi mã Vercel', async () => {
  const f = fakeFetch(SKILLS_DAY1);
  const r = await readSkillsSh(f, 'tok');
  assert.equal(r.error, undefined);
  assert.equal(r.skills.length, 2, 'bản sao (isDuplicate) bị bỏ');
  const figma = r.skills.find((s) => s.name === 'figma-auto-layout-pro')!;
  assert.equal(figma.skillsShId, 'figma-tools/figma-auto-layout-pro/figma-auto-layout-pro');
  assert.deepEqual(figma.metrics, { installs: 8420, installsHour: 83, installsHourChange: 52 }, 'installs là tổng, không phải số trong giờ');
  assert.equal(figma.suspect, undefined);
  assert.ok(f.calls.every((c) => c.headers.authorization === 'Bearer tok'));
  assert.ok(f.calls.some((c) => /view=hot/.test(c.url)) && f.calls.some((c) => /view=all-time/.test(c.url)));
});

test('skills.sh: lượt cài trong giờ bằng tổng (hôm qua chưa có lượt nào) thì đánh dấu nghi ngờ', async () => {
  const r = await readSkillsSh(fakeFetch({ 'view=hot': 'skillssh-hot-campaign.json', 'view=all-time': 'skillssh-alltime-campaign.json' }), 'tok');
  const bad = r.skills.find((s) => s.name === 'telegram-bot-automation')!;
  const good = r.skills.find((s) => s.name === 'figma-auto-layout-pro')!;
  assert.equal(bad.suspect, true);
  assert.equal(good.suspect, undefined);
});

test('Claude Skills Hub: kho đọc từ trường source.repo của API thật', async () => {
  const r = await readClaudeSkillsHub(fakeFetch({ 'claudeskills.info': 'hub-real.json' }));
  assert.equal(r.skills[0].repo, 'mattpocock/skills');
  assert.equal(r.skills[0].url, 'https://github.com/mattpocock/skills/tree/HEAD/skills/productivity/grill-me');
});
test('skills.sh: thiếu mã Vercel thì báo lỗi, không gọi mạng', async () => {
  const f = fakeFetch({});
  const r = await readSkillsSh(f, undefined);
  assert.equal(r.skills.length, 0);
  assert.match(r.error!, /OIDC/);
  assert.equal(f.calls.length, 0);
});

test('GitHub: gộp kho trùng giữa các chủ đề, lấy số sao', async () => {
  const f = fakeFetch({ 'api.github.com/search/repositories': 'github-search.json' });
  const r = await readGitHub(f, 'gh', '2026-09-22');
  const sample = JSON.parse(fixture('github-search.json')).items;
  assert.equal(f.calls.length, SKILL_TOPICS.length);
  assert.equal(r.skills.length, sample.length);
  assert.equal(r.skills[0].repo, sample[0].full_name.toLowerCase());
  assert.equal(r.skills[0].metrics.stars, sample[0].stargazers_count);
  assert.match(decodeURIComponent(f.calls[0].url), /pushed:>=2026-09-22/);
});

test('Danh sách awesome: chỉ lấy dòng có kho GitHub', () => {
  const s = parseMarkdownList(fixture('awesome-readme.md'), 'awesome-list');
  assert.deepEqual(s.map((x) => x.repo), ['figma-tools/figma-auto-layout-pro', 'apple-kit/hig-review']);
  assert.equal(s[1].description, 'Checks iPhone screens against Apple guidelines');
});

test('Danh sách awesome: một danh sách lỗi thì vẫn đọc danh sách khác', async () => {
  const f = fakeFetch({ 'me/list-ok/': 'awesome-readme.md', 'me/list-bad/': 500 });
  const r = await readAwesomeLists(f, ['me/list-bad', 'me/list-ok']);
  assert.equal(r.error, undefined);
  assert.equal(r.skills.length, 2);
});

test('Anthropic: mỗi thư mục con là một skill, bỏ file', async () => {
  const r = await readAnthropic(fakeFetch({ 'anthropics/skills/contents/skills': 'anthropic-contents.json' }), undefined);
  assert.deepEqual(r.skills.map((s) => s.name), ['pdf', 'docx']);
  assert.ok(r.skills.every((s) => s.repo === 'anthropics/skills'));
});

test('Hacker News: bài trùng giữa các truy vấn chỉ tính một lần, tìm kho trong link và nội dung', async () => {
  const f = fakeFetch({ 'hn.algolia.com': 'hn.json' });
  const r = await readHackerNews(f, 1797700000);
  assert.equal(r.mentions.length, 2);
  assert.deepEqual(r.mentions[0].repos, ['apple-kit/hig-review']);
  assert.deepEqual(r.mentions[1].repos, ['figma-tools/figma-auto-layout-pro', 'apple-kit/hig-review']);
  assert.equal(r.mentions[0].points, 212);
  assert.match(f.calls[0].url, /created_at_i%3E1797700000/);
});

test('Stack Overflow: lấy kho trong nội dung câu hỏi', async () => {
  const r = await readStackOverflow(fakeFetch({ 'api.stackexchange.com': 'so.json' }), 1797700000);
  assert.equal(r.mentions.length, 1);
  assert.deepEqual(r.mentions[0].repos, ['figma-tools/figma-auto-layout-pro']);
});

test('SkillsMP, Claude Skills Hub, Claude Marketplaces', async () => {
  const mp = await readSkillsMp(fakeFetch({ 'skillsmp.com': 'skillsmp.json' }));
  assert.equal(mp.skills[0].repo, 'tokens-studio/design-token-sync');
  assert.equal(mp.skills.length, 1, 'cùng skill ở 2 truy vấn chỉ tính một lần');
  const hub = await readClaudeSkillsHub(fakeFetch({ 'claudeskills.info': 'hub.json' }));
  assert.equal(hub.skills[0].metrics.stars, 1050);
  const cm = await readClaudeMarketplaces(fakeFetch({ 'claudemarketplaces.com': 'marketplaces.txt' }));
  assert.deepEqual(cm.skills.map((s) => s.repo), ['writekit/ux-copy-polish', 'flowkit/screen-flow-map']);
});

test('collectAll: nguồn lỗi nằm trong "missing", các nguồn khác vẫn có kết quả', async () => {
  const f = fakeFetch({ 'hn.algolia.com': 'hn.json', 'api.github.com/search': 'github-search.json', 'claudeskills.info': 503 });
  const r = await collectAll(f, { now: new Date('2026-12-21T00:00:00Z'), githubToken: 'gh' });
  assert.equal(r.results.length, 9);
  const missing = r.missing.map((m) => m.source).sort();
  assert.ok(missing.includes('skills.sh'));
  assert.ok(missing.includes('claude-skills-hub'));
  assert.ok(!missing.includes('hackernews'));
  assert.ok(r.results.find((x) => x.source === 'github')!.skills.length > 0);
});
