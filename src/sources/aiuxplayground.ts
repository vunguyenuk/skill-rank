// AI UX Playground (aiuxplayground.com/skills): danh sách skill do người chọn, mỗi trang skill có link "View source" tới GitHub.
// Đọc sitemap.xml để có các trang /skills/<slug> và ngày cập nhật; chỉ tải lại trang đã đổi (lastmod) so với lần trước.
// Gọi lần lượt, mỗi lúc tối đa 3 trang. Không dùng con số không nhãn trên trang (không rõ là gì), chỉ lấy:
// kho GitHub + tên thư mục skill (để ghép với nguồn khác) và nhóm của trang (để gắn ngành khi skill chưa có ngành).
import type { Fetcher, RawSkill, SourceResult } from '../types.ts';
import type { Field } from '../fields.ts';
import { getText, repoFromUrl, safely } from '../util.ts';

const ORIGIN = 'https://aiuxplayground.com';
/** Trang trong /skills/ không phải trang một skill: trang theo vai trò, theo nhóm, và các trang hướng dẫn không có link nguồn. */
const NOT_SKILL = /^(for-[a-z-]+|category)$/;
const MAX_PAGES = 400;
const PARALLEL = 3;

/** Nhóm trên trang -> ngành của bảng. Nhóm "Career" không gắn ngành. */
const CATEGORY_FIELD: Record<string, Field> = {
  'ux design': 'Design', 'visual design': 'Design', brand: 'Design', 'design systems': 'Design', accessibility: 'Design',
  product: 'Product', engineering: 'Engineering', content: 'Writing', marketing: 'Writing',
};

export interface AiuxPage { lastmod?: string; repo?: string; folder?: string; url?: string; category?: string }
export interface AiuxCache {
  read(): Promise<Record<string, AiuxPage> | undefined>;
  write(pages: Record<string, AiuxPage>): Promise<void>;
}

/** Các trang skill trong sitemap: slug -> lastmod. */
export function skillPagesFromSitemap(xml: string): Map<string, string | undefined> {
  const out = new Map<string, string | undefined>();
  for (const m of xml.matchAll(/<url>([\s\S]*?)<\/url>/g)) {
    const loc = /<loc>\s*([^<\s]+)\s*<\/loc>/.exec(m[1])?.[1];
    const lastmod = /<lastmod>\s*([^<\s]+)\s*<\/lastmod>/.exec(m[1])?.[1];
    const slug = loc && /^https:\/\/aiuxplayground\.com\/skills\/([a-z0-9-]+)\/?$/.exec(loc)?.[1];
    if (slug && !NOT_SKILL.test(slug)) out.set(slug, lastmod);
  }
  return out;
}

/** Từ HTML một trang skill: link nguồn GitHub (tree/blob tới thư mục skill) và nhóm trong thẻ title. */
export function parseSkillPage(html: string): Omit<AiuxPage, 'lastmod'> {
  const page: Omit<AiuxPage, 'lastmod'> = {};
  const link = /href="(https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\/(?:tree|blob)\/[^"#?]+)"/.exec(html)?.[1];
  if (link) {
    const repo = repoFromUrl(link);
    const parts = link.replace(/\/SKILL\.md$/i, '').split('/').filter(Boolean);
    // https: / github.com / owner / repo / tree / ref / ...thư mục; thư mục cuối là tên skill (trừ khi chỉ trỏ tới gốc kho).
    const folder = parts.length > 6 ? decodeURIComponent(parts.at(-1)!) : undefined;
    if (repo) Object.assign(page, { repo, folder, url: link });
  }
  // "Frontend Design · UX Design Agent Skill | AI UX Playground"
  const title = /<title>([^<]*)<\/title>/i.exec(html)?.[1]?.replace(/&amp;/g, '&');
  const category = title && /·\s*(.+?)\s+Agent Skill\b/.exec(title)?.[1];
  if (category) page.category = category;
  return page;
}

export function fieldOfCategory(category: string | undefined): Field[] {
  const f = category ? CATEGORY_FIELD[category.trim().toLowerCase()] : undefined;
  return f ? [f] : [];
}

export function readAiuxPlayground(fetcher: Fetcher, cache?: AiuxCache): Promise<SourceResult> {
  return safely('aiuxplayground', async () => {
    const listed = skillPagesFromSitemap(await getText(fetcher, `${ORIGIN}/sitemap.xml`));
    if (listed.size === 0) throw new Error('sitemap has no /skills/ pages');
    const before = (await cache?.read().catch(() => undefined)) ?? {};
    const pages: Record<string, AiuxPage> = {};
    const toFetch: string[] = [];
    for (const [slug, lastmod] of [...listed].slice(0, MAX_PAGES)) {
      const old = before[slug];
      if (old && lastmod && old.lastmod === lastmod) pages[slug] = old;
      else toFetch.push(slug);
    }
    let failed = 0;
    for (let i = 0; i < toFetch.length; i += PARALLEL) {
      await Promise.all(toFetch.slice(i, i + PARALLEL).map(async (slug) => {
        try {
          pages[slug] = { lastmod: listed.get(slug), ...parseSkillPage(await getText(fetcher, `${ORIGIN}/skills/${slug}`)) };
        } catch {
          failed++;
          if (before[slug]) pages[slug] = before[slug];
        }
      }));
    }
    if (cache) await cache.write(pages).catch(() => {});
    const skills: RawSkill[] = Object.values(pages)
      .filter((p) => p.repo && p.url)
      .map((p) => ({ source: 'aiuxplayground', name: p.folder ?? p.repo!.split('/')[1], repo: p.repo, url: p.url!,
        fields: fieldOfCategory(p.category), metrics: {} }));
    if (skills.length === 0) throw new Error(`no skill pages with a GitHub source (${toFetch.length} fetched, ${failed} failed)`);
    return { skills, mentions: [] };
  });
}
