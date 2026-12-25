// /robots.txt và /sitemap.xml (rewrite trong vercel.json). Dựng theo tên miền chạy thật và ngày của bảng.
import { siteOrigin, isProduction, robotsTxt, sitemapXml } from '../src/web/site.ts';
import { hasFailedAudit, skillPath } from '../src/web/render.ts';
import type { Board } from '../src/board.ts';

const LATEST = 'https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/latest.json';

export async function GET(request: Request): Promise<Response> {
  const url = new URL(request.url);
  const origin = siteOrigin(url.origin);
  if (url.searchParams.get('f') === 'sitemap') {
    let date: string | undefined;
    let paths: string[] = [];
    try {
      const res = await fetch(LATEST, { headers: { accept: 'application/json' } });
      if (res.ok) {
        const board = (await res.json()) as Board;
        date = board.date;
        paths = (board.skills ?? []).filter((s) => !hasFailedAudit(s)).map(skillPath).filter((p): p is string => Boolean(p));
      }
    } catch {
      // Không lấy được ngày thì bỏ lastmod, sitemap vẫn đúng.
    }
    return new Response(sitemapXml(origin, date, paths), {
      headers: { 'content-type': 'application/xml; charset=utf-8', 'cache-control': 'public, max-age=3600' },
    });
  }
  return new Response(robotsTxt(origin, isProduction()), {
    headers: { 'content-type': 'text/plain; charset=utf-8', 'cache-control': 'public, max-age=3600' },
  });
}
