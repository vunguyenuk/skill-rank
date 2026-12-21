// Thảo luận: Hacker News (Algolia, không cần khóa) và Stack Overflow (Stack Exchange API).
import type { Fetcher, Mention, SourceResult } from '../types.ts';
import { getJson, reposInText, safely } from '../util.ts';

export const DISCUSSION_QUERIES = ['claude skill', 'agent skill', 'SKILL.md'];

interface HnHit { objectID: string; title?: string; url?: string | null; story_text?: string | null; points?: number; num_comments?: number; created_at: string }

/** sinceUnix: chỉ lấy bài từ mốc này (giây). */
export function readHackerNews(fetcher: Fetcher, sinceUnix: number, queries = DISCUSSION_QUERIES): Promise<SourceResult> {
  return safely('hackernews', async () => {
    const seen = new Map<string, Mention>();
    for (const q of queries) {
      const url = `https://hn.algolia.com/api/v1/search_by_date?query=${encodeURIComponent(q)}&tags=story&numericFilters=created_at_i%3E${sinceUnix}&hitsPerPage=100`;
      const body = await getJson<{ hits?: HnHit[] }>(fetcher, url);
      for (const h of body.hits ?? []) {
        if (seen.has(h.objectID)) continue;
        seen.set(h.objectID, { source: 'hackernews', url: `https://news.ycombinator.com/item?id=${h.objectID}`, title: h.title ?? '',
          points: h.points ?? 0, comments: h.num_comments ?? 0,
          repos: reposInText(`${h.url ?? ''} ${h.story_text ?? ''}`), createdAt: h.created_at });
      }
    }
    return { skills: [], mentions: [...seen.values()] };
  });
}

interface SoItem { question_id: number; title: string; link: string; score: number; answer_count: number; body?: string; creation_date: number }

export function readStackOverflow(fetcher: Fetcher, sinceUnix: number, key?: string, queries = DISCUSSION_QUERIES): Promise<SourceResult> {
  return safely('stackoverflow', async () => {
    const seen = new Map<number, Mention>();
    for (const q of queries) {
      const url = `https://api.stackexchange.com/2.3/search/advanced?order=desc&sort=creation&site=stackoverflow&filter=withbody&pagesize=100&q=${encodeURIComponent(q)}&fromdate=${sinceUnix}${key ? `&key=${key}` : ''}`;
      const body = await getJson<{ items?: SoItem[] }>(fetcher, url);
      for (const it of body.items ?? []) {
        if (seen.has(it.question_id)) continue;
        seen.set(it.question_id, { source: 'stackoverflow', url: it.link, title: it.title, points: it.score, comments: it.answer_count,
          repos: reposInText(it.body ?? ''), createdAt: new Date(it.creation_date * 1000).toISOString() });
      }
    }
    return { skills: [], mentions: [...seen.values()] };
  });
}
