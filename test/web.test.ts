import { test } from 'node:test';
import assert from 'node:assert/strict';
import { renderBoard, esc, safeUrl, scoreText, matches, cleanField, cleanQuery } from '../src/web/render.ts';
import { robotsTxt, sitemapXml } from '../src/web/site.ts';
import { isBlockedAgent } from '../src/web/guard.ts';
import type { Board, BoardSkill } from '../src/board.ts';

const skill = (over: Partial<BoardSkill>): BoardSkill => ({
  rank: 1, key: 'a/b#x', aliases: [], name: 'x', repo: 'a/b', url: 'https://skills.sh/a/b/x', fields: ['Design'],
  gain: 4005, gainBasis: 'daily' as BoardSkill['gainBasis'], installs: 1016725, prs7d: 3, prDays7d: 2, discussion: 0,
  mentions: [], sources: ['skills.sh', 'github'], score: 9.244, rankChange: 2, safety: 'checked', isNew: false, ...over,
});
const board = (skills: BoardSkill[]): Board => ({ date: '2026-12-24', generatedAt: '2026-12-24T00:05:00Z', firstDay: false, comparedTo: '2026-12-23', skills, missing: [] });

test('scores always show 3 decimals', () => {
  assert.equal(scoreText(9.244), '9.244');
  assert.equal(scoreText(8.77), '8.770');
  assert.equal(scoreText(8), '8.000');
});

test('no dash under the score when the place did not change', () => {
  const html = renderBoard(board([skill({ rankChange: 0 })]), { origin: 'https://x.test' });
  const summary = html.slice(html.indexOf('<summary>'), html.indexOf('</summary>'));
  assert.ok(!summary.includes('—'));
  assert.ok(!summary.includes('class="chg'));
});

test('text from the board is escaped and only https links survive', () => {
  assert.equal(esc('<script>"x"</script>'), '&lt;script&gt;&quot;x&quot;&lt;/script&gt;');
  assert.equal(safeUrl('javascript:alert(1)'), undefined);
  assert.equal(safeUrl('http://example.com'), undefined);
  assert.equal(safeUrl('https://skills.sh/a'), 'https://skills.sh/a');
  const html = renderBoard(board([skill({ name: '<img src=x onerror=alert(1)>', description: '<script>bad()</script>', url: 'javascript:alert(1)' })]), { origin: 'https://x.test' });
  assert.ok(!html.includes('<img src=x'));
  assert.ok(!html.includes('<script>bad'));
  assert.ok(!html.includes('javascript:'));
});

test('the page ships no scripts or inline styles and hides failed audits', () => {
  const html = renderBoard(board([
    skill({ key: 'ok', name: 'kept-skill' }),
    skill({ key: 'bad', name: 'failed-skill', audit: { state: 'audited', results: [{ provider: 'Socket', status: 'fail' }] } }),
  ]), { origin: 'https://x.test' });
  // Chỉ một khối dữ liệu cho máy tìm kiếm (không chạy được), không có script nào khác.
  assert.equal((html.match(/<script/gi) ?? []).length, 1);
  assert.ok(html.includes('<script type="application/ld+json">'));
  assert.ok(!/\sstyle=/i.test(html));
  assert.ok(!/\son[a-z]+=/i.test(html));
  assert.ok(html.includes('kept-skill'));
  assert.ok(!html.includes('failed-skill'));
  assert.ok(html.includes('9.244'));
  assert.ok(html.includes('1,016,725'));
});

test('known scrapers and empty user agents are turned away, browsers are not', () => {
  assert.equal(isBlockedAgent(''), true);
  assert.equal(isBlockedAgent('curl/8.5.0'), true);
  assert.equal(isBlockedAgent('Mozilla/5.0 (compatible; GPTBot/1.2; +https://openai.com/gptbot)'), true);
  assert.equal(isBlockedAgent('python-requests/2.32'), true);
  assert.equal(isBlockedAgent('Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.2 Mobile/15E148 Safari/604.1'), false);
  assert.equal(isBlockedAgent('Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)'), false);
});

test('structured data cannot break out of its block', () => {
  const html = renderBoard(board([skill({ name: '</script><script>alert(1)</script>' })]), { origin: 'https://x.test' });
  const block = html.slice(html.indexOf('<script type="application/ld+json">'), html.indexOf('</script>', html.indexOf('ld+json')) + 9);
  assert.ok(!block.slice(30, -9).includes('<'));
  assert.equal((html.match(/<script/gi) ?? []).length, 1);
  const json = JSON.parse(block.replace('<script type="application/ld+json">', '').replace('</script>', ''));
  assert.equal(json['@type'], 'ItemList');
  assert.equal(json.itemListElement[0].name, '</script><script>alert(1)</script>');
});

test('search matches name, author and description, and keeps the real rank', () => {
  const a = skill({ key: 'a', name: 'figma-to-code', repo: 'vercel-labs/skills', description: 'Turn frames into React' });
  const b = skill({ key: 'b', name: 'tdd', repo: 'mattpocock/skills', fields: ['Engineering'], description: 'Write tests first' });
  assert.ok(matches(a, 'FIGMA'));
  assert.ok(matches(b, 'mattpocock tests'));
  assert.ok(!matches(b, 'figma'));
  const html = renderBoard(board([a, b]), { origin: 'https://x.test', q: 'tests' });
  assert.ok(html.includes('tdd'));
  assert.ok(!html.includes('>figma-to-code<'));
  assert.ok(html.includes('<span class="rank" aria-hidden="true">02</span>'));
  assert.ok(html.includes('1 of 2 skills match “tests”'));
  assert.ok(html.includes('noindex'));
});

test('field chips filter and show exact counts', () => {
  const a = skill({ key: 'a', name: 'alpha', fields: ['Design'] });
  const b = skill({ key: 'b', name: 'beta', fields: ['Engineering'] });
  const html = renderBoard(board([a, b]), { origin: 'https://x.test', field: 'engineering' });
  assert.ok(!html.includes('>alpha<'));
  assert.ok(html.includes('>beta<'));
  assert.ok(html.includes('class="chip on" href="/?field=engineering" aria-current="true">Engineering<span class="n">1</span>'));
  assert.equal(cleanField('ENGINEERING'), 'engineering');
  assert.equal(cleanField('<x>'), undefined);
  assert.equal(cleanQuery('a\u0000b'), 'a b');
  assert.equal(cleanQuery('x'.repeat(200)).length, 80);
});

test('the home page is indexable with social cards, previews are not', () => {
  const html = renderBoard(board([skill({})]), { origin: 'https://skillrank.test', indexable: true });
  assert.ok(!html.includes('noindex'));
  assert.ok(html.includes('<link rel="canonical" href="https://skillrank.test/">'));
  assert.ok(html.includes('og:image" content="https://skillrank.test/web/og.png"'));
  assert.ok(html.includes('twitter:card" content="summary_large_image"'));
  assert.ok(renderBoard(board([skill({})]), { origin: 'https://x.test', indexable: false }).includes('noindex'));
});

test('robots lets search engines in, keeps AI crawlers out, and points to the sitemap', () => {
  const r = robotsTxt('https://skillrank.test', true);
  assert.ok(r.includes('User-agent: GPTBot'));
  assert.ok(r.includes('Allow: /$'));
  assert.ok(r.includes('Sitemap: https://skillrank.test/sitemap.xml'));
  assert.ok(!/User-agent: Googlebot/i.test(r));
  assert.equal(robotsTxt('https://x.test', false), 'User-agent: *\nDisallow: /\n');
  const m = sitemapXml('https://skillrank.test', '2026-12-25');
  assert.ok(m.includes('<loc>https://skillrank.test/</loc><lastmod>2026-12-25</lastmod>'));
});

test('search engines and link previews are not turned away', () => {
  for (const ua of [
    'Mozilla/5.0 AppleWebKit/537.36 (KHTML, like Gecko; compatible; Googlebot/2.1; +http://www.google.com/bot.html) Chrome/131.0.6778.204 Safari/537.36',
    'Mozilla/5.0 AppleWebKit/537.36 (KHTML, like Gecko; compatible; bingbot/2.0; +http://www.bing.com/bingbot.htm) Chrome/131.0.0.0 Safari/537.36',
    'DuckDuckBot/1.1; (+http://duckduckgo.com/duckduckbot.html)',
    'facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)',
    'Twitterbot/1.0',
    'LinkedInBot/1.0 (compatible; Mozilla/5.0; Apache-HttpClient +http://www.linkedin.com)',
    'Slackbot-LinkExpanding 1.0 (+https://api.slack.com/robots)',
    'Mozilla/5.0 (compatible; Discordbot/2.0; +https://discordapp.com)',
  ]) assert.equal(isBlockedAgent(ua), false, ua);
});
