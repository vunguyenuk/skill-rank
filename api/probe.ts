// Tạm thời: xem vì sao Blob trả 429 cho hàm. Sẽ xoá trước khi gộp.
export async function GET(): Promise<Response> {
  const out: unknown[] = [];
  for (const ua of [undefined, 'Mozilla/5.0 SkillRankWeb']) {
    const res = await fetch('https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/latest.json', { headers: ua ? { 'user-agent': ua } : {} });
    const h: Record<string, string> = {};
    res.headers.forEach((v, k) => { if (!/cookie/i.test(k)) h[k] = v; });
    out.push({ ua: ua ?? 'default', status: res.status, headers: h, body: res.ok ? 'ok' : (await res.text()).slice(0, 300) });
  }
  return new Response(JSON.stringify(out, null, 2), { headers: { 'content-type': 'application/json', 'cache-control': 'no-store' } });
}
