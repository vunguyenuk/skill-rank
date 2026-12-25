// Tên miền chạy thật của trang, dùng cho canonical, sitemap, robots và ảnh chia sẻ.
// Vercel tự cấp VERCEL_PROJECT_PRODUCTION_URL; bản xem thử vẫn trỏ canonical về tên miền chạy thật.
export function siteOrigin(fallback: string): string {
  const host = process.env.VERCEL_PROJECT_PRODUCTION_URL;
  return host && /^[a-z0-9.-]+$/i.test(host) ? `https://${host}` : fallback;
}

export function isProduction(): boolean {
  return process.env.VERCEL_ENV === 'production';
}

/** robots.txt: máy tìm kiếm được đọc trang bảng, bot gom dữ liệu cho AI bị từ chối. Bản xem thử chặn hết. */
export function robotsTxt(origin: string, production: boolean): string {
  if (!production) return 'User-agent: *\nDisallow: /\n';
  const ai = [
    'GPTBot', 'ChatGPT-User', 'OAI-SearchBot', 'CCBot', 'ClaudeBot', 'Claude-Web', 'anthropic-ai', 'Google-Extended',
    'PerplexityBot', 'Bytespider', 'Amazonbot', 'Applebot-Extended', 'Meta-ExternalAgent', 'FacebookBot', 'Diffbot',
    'cohere-ai', 'ImagesiftBot', 'Omgilibot', 'Timpibot', 'AhrefsBot', 'SemrushBot', 'MJ12bot', 'DotBot',
  ];
  return [
    '# SkillRank: search engines may list the board page. AI data crawlers are asked not to collect it.',
    ...ai.map((a) => `User-agent: ${a}`),
    'Disallow: /',
    '',
    'User-agent: *',
    'Allow: /$',
    'Allow: /week',
    'Allow: /skill/',
    'Allow: /privacy',
    'Allow: /support',
    'Allow: /web/',
    'Disallow: /?',
    'Disallow: /api/',
    '',
    `Sitemap: ${origin}/sitemap.xml`,
    '',
  ].join('\n');
}

export function sitemapXml(origin: string, boardDate: string | undefined, skillPaths: string[] = []): string {
  const day = boardDate && /^\d{4}-\d{2}-\d{2}$/.test(boardDate) ? boardDate : undefined;
  const url = (path: string, freq: string, priority: string, lastmod?: string) =>
    `<url><loc>${origin}${path}</loc>${lastmod ? `<lastmod>${lastmod}</lastmod>` : ''}<changefreq>${freq}</changefreq><priority>${priority}</priority></url>`;
  return `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${[
    url('/', 'daily', '1.0', day),
    url('/week', 'daily', '0.8', day),
    ...skillPaths.filter((p) => /^\/skill\/[A-Za-z0-9._-]+\/[A-Za-z0-9._-]+\/[A-Za-z0-9._-]+$/.test(p)).map((p) => url(p, 'daily', '0.6', day)),
    url('/support', 'monthly', '0.3'),
    url('/privacy', 'yearly', '0.2'),
  ].join('')}</urlset>\n`;
}
