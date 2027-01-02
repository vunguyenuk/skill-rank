import { test } from 'node:test';
import assert from 'node:assert/strict';
import { descriptionText, readTokenCounts, tokenPace, TOKEN_MODEL } from '../src/sources/tokens.ts';
import { net } from '../src/util.ts';
import type { Fetcher } from '../src/types.ts';

tokenPace.gapMs = 0;
net.retryDelayMs = 0;

/** Máy đếm giả: khung 7 token + số ký tự của nội dung (đủ để kiểm phép trừ khung). */
const FRAMING = 7;
const fakeCount = (content: string) => FRAMING + content.length;

function fakeApi(opts: { fail?: (content: string) => number | undefined } = {}) {
  const seen: { key: string | null; version: string | null; model: string; content: string }[] = [];
  const f: Fetcher = async (url, init) => {
    assert.equal(url, 'https://api.anthropic.com/v1/messages/count_tokens');
    const h = new Headers(init?.headers);
    const body = JSON.parse(String(init?.body));
    const content = body.messages[0].content as string;
    seen.push({ key: h.get('x-api-key'), version: h.get('anthropic-version'), model: body.model, content });
    const status = opts.fail?.(content);
    if (status) return new Response('{"error":"nope"}', { status });
    return Response.json({ input_tokens: fakeCount(content) });
  };
  return { f, seen };
}

test('token: không có khóa thì không gọi API, để trống và báo thiếu', async () => {
  let called = false;
  const out = await readTokenCounts(async () => { called = true; return new Response(); }, undefined, [{ key: 'a', text: 'x' }]);
  assert.equal(called, false);
  assert.equal(out.counts.size, 0);
  assert.match(out.error ?? '', /missing ANTHROPIC_API_KEY/);
});

test('token: đếm cả SKILL.md và tên + mô tả, trừ đúng phần khung đo bằng tin nhắn "a"', async () => {
  const { f, seen } = fakeApi();
  const text = '---\nname: frontend-design\ndescription: Build UI\n---\n# Body';
  const out = await readTokenCounts(f, 'k-test', [{ key: 's1', name: 'frontend-design', description: 'Build UI', text }]);
  assert.equal(out.error, undefined);
  assert.deepEqual(out.counts.get('s1'), {
    skillMdTokens: text.length,
    descriptionTokens: 'name: frontend-design\ndescription: Build UI'.length,
  });
  assert.equal(seen[0].content, 'a');
  assert.ok(seen.every((s) => s.model === TOKEN_MODEL && s.key === 'k-test' && s.version === '2023-06-01'));
  assert.equal(seen.length, 3);
});

test('token: thiếu tên hoặc mô tả thì chỉ có số của cả file', async () => {
  const { f } = fakeApi();
  const out = await readTokenCounts(f, 'k', [{ key: 's', description: 'only desc', text: 'abc' }]);
  assert.deepEqual(out.counts.get('s'), { skillMdTokens: 3 });
  assert.equal(descriptionText('n', undefined), undefined);
});

test('token: mốc "a" lỗi thì bỏ cả lần đếm, không đoán số', async () => {
  const { f } = fakeApi({ fail: (c) => (c === 'a' ? 401 : undefined) });
  const out = await readTokenCounts(f, 'bad', [{ key: 's', text: 'abc' }]);
  assert.equal(out.counts.size, 0);
  assert.equal(out.error, 'count_tokens HTTP 401');
  assert.doesNotMatch(out.error ?? '', /bad/);
});

test('token: một skill lỗi thì bỏ skill đó, skill khác vẫn có số', async () => {
  const { f } = fakeApi({ fail: (c) => (c === 'boom' ? 400 : undefined) });
  const out = await readTokenCounts(f, 'k', [{ key: 'x', text: 'boom' }, { key: 'y', text: 'fine' }]);
  assert.equal(out.counts.has('x'), false);
  assert.deepEqual(out.counts.get('y'), { skillMdTokens: 4 });
  assert.match(out.error ?? '', /1 token count\(s\) failed/);
});

test('token: bị giới hạn lượt (429) thì thử lại một lần rồi mới bỏ', async () => {
  let hits = 0;
  const { f } = fakeApi({ fail: (c) => (c === 'slow' && hits++ === 0 ? 429 : undefined) });
  const out = await readTokenCounts(f, 'k', [{ key: 's', text: 'slow' }]);
  assert.deepEqual(out.counts.get('s'), { skillMdTokens: 4 });
});

test('token: hết giờ thì các skill còn lại để trống và ghi rõ', async () => {
  const { f, seen } = fakeApi();
  const out = await readTokenCounts(f, 'k', [{ key: 'a', text: 'x' }, { key: 'b', text: 'y' }], Date.now() - 1);
  assert.equal(out.counts.size, 0);
  assert.equal(seen.length, 0, 'hết giờ từ đầu thì không gọi lượt nào');
  assert.match(out.error ?? '', /2 skill\(s\) not counted: out of time/);
});

test('token: hết giờ giữa chừng thì không gọi thêm lượt nào, kể cả phần mô tả của skill đang đếm', async () => {
  let now = 1_000;
  const realNow = Date.now;
  Date.now = () => now;
  try {
    const seen: string[] = [];
    const f: Fetcher = async (_url, init) => {
      const content = JSON.parse(String(init?.body)).messages[0].content as string;
      seen.push(content);
      if (content === 'whole file') now = 5_000; // lượt này làm lố hạn chót
      return Response.json({ input_tokens: fakeCount(content) });
    };
    const out = await readTokenCounts(f, 'k', [
      { key: 'a', name: 'n', description: 'd', text: 'whole file' },
      { key: 'b', text: 'next' },
    ], 2_000);
    assert.deepEqual(seen, ['a', 'whole file'], 'không gọi phần mô tả hay skill sau khi đã quá hạn');
    assert.deepEqual(out.counts.get('a'), { skillMdTokens: 'whole file'.length });
    assert.equal(out.counts.has('b'), false);
    assert.match(out.error ?? '', /2 count\(s\) skipped: out of time/);
  } finally {
    Date.now = realNow;
  }
});
