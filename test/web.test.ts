import { test } from 'node:test';
import assert from 'node:assert/strict';
import { renderBoard, esc, safeUrl, scoreText } from '../src/web/render.ts';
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
  assert.ok(!html.includes('<script'));
  assert.ok(!html.includes('javascript:'));
});

test('the page ships no scripts or inline styles and hides failed audits', () => {
  const html = renderBoard(board([
    skill({ key: 'ok', name: 'kept-skill' }),
    skill({ key: 'bad', name: 'failed-skill', audit: { state: 'audited', results: [{ provider: 'Socket', status: 'fail' }] } }),
  ]), { origin: 'https://x.test' });
  assert.ok(!/<script/i.test(html));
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
