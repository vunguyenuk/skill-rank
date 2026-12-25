import { test } from 'node:test';
import assert from 'node:assert/strict';
import { skillPagesFromSitemap, parseSkillPage, fieldOfCategory, readAiuxPlayground, type AiuxPage } from '../src/sources/aiuxplayground.ts';
import { mergeSkills } from '../src/merge.ts';
import { rankSkills } from '../src/score.ts';
import { net } from '../src/util.ts';
import type { Fetcher, SourceResult } from '../src/types.ts';

net.retryDelayMs = 0;

const SITEMAP = `<?xml version="1.0"?><urlset>
<url><loc>https://aiuxplayground.com/skills</loc><lastmod>2026-11-16</lastmod></url>
<url><loc>https://aiuxplayground.com/skills/for-designers</loc><lastmod>2026-11-16</lastmod></url>
<url><loc>https://aiuxplayground.com/skills/category/ui-design</loc><lastmod>2026-11-16</lastmod></url>
<url><loc>https://aiuxplayground.com/skills/frontend-design</loc><lastmod>2026-04-08</lastmod></url>
<url><loc>https://aiuxplayground.com/skills/web-interface-guidelines</loc><lastmod>2026-05-01</lastmod></url>
<url><loc>https://aiuxplayground.com/skills/polish-ui</loc><lastmod>2026-06-01</lastmod></url>
<url><loc>https://aiuxplayground.com/pattern/streaming</loc></url>
</urlset>`;

const page = (title: string, href?: string) => `<html><head><title>${title}</title></head><body>
<a href="https://github.com/anthropics.png">Anthropic</a>${href ? `<a href="${href}">View source</a>` : ''}<span>45.5k</span></body></html>`;

const PAGES: Record<string, string> = {
  'frontend-design': page('Frontend Design · UX Design Agent Skill | AI UX Playground', 'https://github.com/anthropics/skills/tree/main/skills/frontend-design'),
  'web-interface-guidelines': page('Web Design Guidelines · UX Design Agent Skill | AI UX Playground', 'https://github.com/vercel-labs/agent-skills/blob/main/skills/web-design-guidelines/SKILL.md'),
  'polish-ui': page('Polish UI · Skills for designers | AI UX Playground'),
};

const fetcher = (calls: string[]): Fetcher => async (url) => {
  const u = String(url);
  calls.push(u);
  if (u.endsWith('/sitemap.xml')) return new Response(SITEMAP);
  const slug = u.split('/skills/')[1];
  return PAGES[slug] ? new Response(PAGES[slug]) : new Response('no', { status: 404 });
};

test('sitemap gives skill pages only, with their last update', () => {
  const pages = skillPagesFromSitemap(SITEMAP);
  assert.deepEqual([...pages.keys()], ['frontend-design', 'web-interface-guidelines', 'polish-ui']);
  assert.equal(pages.get('frontend-design'), '2026-04-08');
});

test('a skill page gives its GitHub repo, skill folder and category, and ignores the unlabeled number', () => {
  assert.deepEqual(parseSkillPage(PAGES['frontend-design']), {
    repo: 'anthropics/skills', folder: 'frontend-design', url: 'https://github.com/anthropics/skills/tree/main/skills/frontend-design', category: 'UX Design' });
  assert.equal(parseSkillPage(PAGES['web-interface-guidelines']).folder, 'web-design-guidelines');
  assert.deepEqual(parseSkillPage(PAGES['polish-ui']), {});
  assert.deepEqual(fieldOfCategory('UX Design'), ['Design']);
  assert.deepEqual(fieldOfCategory('Career'), []);
});

test('reads every skill page once, then only pages whose lastmod changed', async () => {
  let stored: Record<string, AiuxPage> | undefined;
  const cache = { read: async () => stored, write: async (p: Record<string, AiuxPage>) => { stored = p; } };
  const first: string[] = [];
  const r1 = await readAiuxPlayground(fetcher(first), cache);
  assert.equal(r1.error, undefined);
  assert.deepEqual(r1.skills.map((s) => [s.name, s.repo, s.fields]), [
    ['frontend-design', 'anthropics/skills', ['Design']],
    ['web-design-guidelines', 'vercel-labs/agent-skills', ['Design']],
  ]);
  assert.ok(r1.skills.every((s) => Object.keys(s.metrics).length === 0), 'no number from the page is used');
  assert.equal(first.length, 4);
  const second: string[] = [];
  await readAiuxPlayground(fetcher(second), cache);
  assert.deepEqual(second, ['https://aiuxplayground.com/sitemap.xml']);
});

test('it counts as one more source for a skill another source already lists, and lends its field only when keywords find none', () => {
  const sh: SourceResult = { source: 'skills.sh', mentions: [], skills: [
    { source: 'skills.sh', name: 'frontend-design', repo: 'anthropics/skills', url: 'https://skills.sh/x', metrics: { installs: 10 } },
    { source: 'skills.sh', name: 'pdf', repo: 'anthropics/skills', url: 'https://skills.sh/y', metrics: { installs: 10 } },
    { source: 'skills.sh', name: 'grill-me', repo: 'mattpocock/skills', url: 'https://skills.sh/z', metrics: { installs: 10 } },
  ] };
  const aiux: SourceResult = { source: 'aiuxplayground', mentions: [], skills: [
    { source: 'aiuxplayground', name: 'frontend-design', repo: 'anthropics/skills', url: 'https://github.com/anthropics/skills/tree/main/skills/frontend-design', fields: ['Design'], metrics: {} },
    { source: 'aiuxplayground', name: 'grill-me', repo: 'mattpocock/skills', url: 'https://github.com/mattpocock/skills/tree/main/grill-me', fields: ['Product'], metrics: {} },
  ] };
  const merged = mergeSkills([sh, aiux]);
  const fd = merged.find((s) => s.key === 'anthropics/skills#frontend-design')!;
  assert.deepEqual(fd.sources.sort(), ['aiuxplayground', 'skills.sh']);
  assert.ok(!merged.find((s) => s.key === 'anthropics/skills#pdf')!.sources.includes('aiuxplayground'));
  const ranked = rankSkills(merged);
  assert.deepEqual(ranked.find((s) => s.key === 'mattpocock/skills#grill-me')!.fields, ['Product']);
  // Từ khóa trong tên đã gắn được ngành (frontend, design), nên giữ ngành theo từ khóa.
  assert.deepEqual(ranked.find((s) => s.key === 'anthropics/skills#frontend-design')!.fields, ['Design', 'Engineering']);
});

test('a broken sitemap is reported as a missing source, not a crash', async () => {
  const r = await readAiuxPlayground(async () => new Response('down', { status: 503 }));
  assert.ok(r.error);
  assert.deepEqual(r.skills, []);
});
