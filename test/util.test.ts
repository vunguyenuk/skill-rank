import { test } from 'node:test';
import assert from 'node:assert/strict';
import { repoFromUrl, reposInText, num } from '../src/util.ts';

test('repoFromUrl lấy owner/repo, chữ thường, bỏ .git và đường dẫn phụ', () => {
  assert.equal(repoFromUrl('https://github.com/Figma-Tools/Figma-Auto-Layout-Pro/tree/main/x'), 'figma-tools/figma-auto-layout-pro');
  assert.equal(repoFromUrl('https://github.com/a/b.git'), 'a/b');
  assert.equal(repoFromUrl('https://github.com/topics/claude-skills'), undefined);
  assert.equal(repoFromUrl('https://example.com/a/b'), undefined);
});

test('reposInText gom kho không trùng', () => {
  assert.deepEqual(reposInText('see https://github.com/A/b and https://github.com/a/B/issues/1 and https://github.com/c/d)'), ['a/b', 'c/d']);
});

test('num đọc số có dấu phẩy', () => {
  assert.equal(num('1,050'), 1050);
  assert.equal(num('x'), undefined);
});

test('mạng: lỗi 5xx hoặc 429 thì thử lại đúng 1 lần, rồi thành công', async () => {
  const { request, net } = await import('../src/util.ts');
  net.retryDelayMs = 0;
  for (const status of [503, 429]) {
    let calls = 0;
    const f = (async () => (++calls === 1 ? new Response('busy', { status }) : new Response('{"ok":true}', { status: 200 }))) as unknown as Parameters<typeof request>[0];
    const res = await request(f, 'https://example.test/x');
    assert.equal(res.status, 200);
    assert.equal(calls, 2);
  }
});

test('mạng: 404 và 403 không thử lại; lỗi mãi thì chỉ thử 2 lần', async () => {
  const { request, net } = await import('../src/util.ts');
  net.retryDelayMs = 0;
  for (const [status, expected] of [[404, 1], [403, 1], [500, 2]] as const) {
    let calls = 0;
    const f = (async () => { calls++; return new Response('x', { status }); }) as unknown as Parameters<typeof request>[0];
    const res = await request(f, 'https://example.test/x');
    assert.equal(res.status, status);
    assert.equal(calls, expected);
  }
});

test('mạng: nguồn treo thì bỏ sau thời hạn và báo lỗi hết giờ', async () => {
  const { request, net } = await import('../src/util.ts');
  const saved = net.timeoutMs;
  net.timeoutMs = 50; net.retryDelayMs = 0;
  let calls = 0;
  // AbortSignal.timeout không giữ tiến trình sống, nên giữ tạm một bộ đếm giờ trong lúc chờ.
  const keepAlive = setInterval(() => {}, 1000);
  const hang = ((_u: string, init?: RequestInit) => new Promise<Response>((_, reject) => {
    calls++;
    init?.signal?.addEventListener('abort', () => reject(init.signal!.reason));
  })) as unknown as Parameters<typeof request>[0];
  await assert.rejects(request(hang, 'https://example.test/slow'), /timeout after 50 ms/);
  assert.equal(calls, 2);
  clearInterval(keepAlive);
  net.timeoutMs = saved;
});
