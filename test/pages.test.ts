import { test } from 'node:test';
import assert from 'node:assert/strict';
import { renderBoard, skillPath } from '../src/web/render.ts';
import { findSkill, renderSkillPage, renderWeek, weekRows } from '../src/web/pages.ts';
import { sitemapXml, robotsTxt } from '../src/web/site.ts';
import type { Board, BoardSkill } from '../src/board.ts';
import type { History } from '../src/history.ts';

const skill = (over: Partial<BoardSkill>): BoardSkill => ({
  rank: 1, key: 'anthropics/skills#frontend-design', aliases: [], name: 'frontend-design', repo: 'anthropics/skills',
  url: 'https://skills.sh/anthropics/skills/frontend-design', fields: ['Design'], gain: 4005, gainBasis: 'daily' as BoardSkill['gainBasis'],
  installs: 1016725, prs7d: 3, prDays7d: 2, discussion: 0, mentions: [], sources: ['skills.sh', 'github'], score: 9.078,
  rankChange: 0, safety: 'checked', isNew: false, description: 'Create distinctive, production-grade frontend interfaces.', ...over,
});
const a = skill({});
const b = skill({ key: 'mattpocock/skills#grill-me', name: 'grill-me', repo: 'mattpocock/skills', score: 8.645, url: 'https://skills.sh/mattpocock/skills/grill-me', description: undefined });
const c = skill({ key: 'nextlevelbuilder/ui-ux-pro-max-skill#*', name: 'ui-ux-pro-max', repo: 'nextlevelbuilder/ui-ux-pro-max-skill', score: 7.759 });
const board: Board = { date: '2026-12-25', generatedAt: '2026-12-25T00:05:00Z', firstDay: false, comparedTo: '2026-12-24', skills: [a, b, c], missing: [] };
const history: History = {
  date: '2026-12-25',
  days: ['2026-12-22', '2026-12-23', '2026-12-24', '2026-12-25'],
  skills: {
    [a.key]: { '2026-12-22': { rank: 9, score: 3 }, '2026-12-23': { rank: 1, score: 9.1 }, '2026-12-24': { rank: 1, score: 9.2 }, '2026-12-25': { rank: 1, score: 9.078 } },
    [b.key]: { '2026-12-24': { rank: 2, score: 8.7 }, '2026-12-25': { rank: 2, score: 8.645 } },
    [c.key]: { '2026-12-25': { rank: 3, score: 7.759 } },
  },
};
const o = { origin: 'https://skillrank.test', indexable: true };

test('each skill gets a safe path, and whole-repo skills use their name', () => {
  assert.equal(skillPath(a), '/skill/anthropics/skills/frontend-design');
  assert.equal(skillPath(c), '/skill/nextlevelbuilder/ui-ux-pro-max-skill/ui-ux-pro-max');
  assert.equal(skillPath(skill({ key: '../x#y' })), undefined);
  assert.equal(findSkill(board, 'mattpocock', 'skills', 'grill-me')?.pos, 2);
  assert.equal(findSkill(board, 'mattpocock', 'skills', '<script>'), undefined);
});

test('a skill page shows the real numbers, safety checks and recent boards from Dec 23', () => {
  const html = renderSkillPage(board, history, findSkill(board, 'anthropics', 'skills', 'frontend-design')!, o);
  assert.ok(html.includes('<title>frontend-design Claude skill: hot score, installs, safety checks · SkillRank</title>'));
  assert.ok(html.includes('content="Create distinctive, production-grade frontend interfaces."'));
  assert.ok(html.includes('<link rel="canonical" href="https://skillrank.test/skill/anthropics/skills/frontend-design">'));
  assert.ok(html.includes('1,016,725'));
  assert.ok(html.includes('9.078'));
  assert.ok(html.includes('skills.sh has not checked this skill yet.'));
  assert.ok(html.includes('Dec 23'));
  assert.ok(!html.includes('Dec 22'));
  assert.ok(html.includes('BreadcrumbList'));
  assert.equal((html.match(/<script/gi) ?? []).length, 1);
  assert.ok(html.includes('More from anthropics today') === false);
});

test('a skill page without its own description gets an honest one', () => {
  const html = renderSkillPage(board, undefined, findSkill(board, 'mattpocock', 'skills', 'grill-me')!, o);
  assert.ok(html.includes('grill-me by mattpocock/skills: rank 2 on today’s SkillRank board'));
});

test('the week page orders by days on the board and shows exact score changes', () => {
  const { days, rows } = weekRows(board, history);
  assert.deepEqual(days, ['2026-12-23', '2026-12-24', '2026-12-25']);
  assert.deepEqual(rows.map((r) => [r.s.name, r.boards, r.best]), [['frontend-design', 3, 1], ['grill-me', 2, 2], ['ui-ux-pro-max', 1, 3]]);
  const html = renderWeek(board, history, o);
  assert.ok(html.includes('3 of 3'));
  assert.ok(html.includes('−0.022</span> since Dec 23'));
  assert.ok(html.includes('New this week'));
  assert.ok(html.includes('href="/skill/mattpocock/skills/grill-me"'));
});

test('board rows link to the skill pages, and the sitemap lists them', () => {
  const html = renderBoard(board, o);
  assert.ok(html.includes('href="/skill/anthropics/skills/frontend-design">Open full page'));
  assert.ok(html.includes('href="/week"'));
  const map = sitemapXml('https://skillrank.test', '2026-12-25', [skillPath(a)!, '/skill/../bad', skillPath(b)!]);
  assert.ok(map.includes('<loc>https://skillrank.test/week</loc>'));
  assert.ok(map.includes('<loc>https://skillrank.test/skill/mattpocock/skills/grill-me</loc>'));
  assert.ok(!map.includes('bad'));
  assert.ok(robotsTxt('https://skillrank.test', true).includes('Allow: /skill/'));
});

test('skill link is named by where it goes', async () => {
  const { skillLinkLabel } = await import('../src/web/render.ts');
  assert.equal(skillLinkLabel('https://github.com/anthropics/skills/tree/main/skills/frontend-design'), 'Skill on GitHub');
  assert.equal(skillLinkLabel('https://skills.sh/anthropics/skills/frontend-design'), 'skills.sh page');
  assert.equal(skillLinkLabel('https://example.com/x'), 'Skill page');
});
