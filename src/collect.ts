// Gọi mọi nguồn cùng lúc. Nguồn lỗi chỉ ghi vào "missing", không dừng cả bảng (đề bài: thiếu nguồn vẫn gửi bảng).
import type { Fetcher, SourceResult } from './types.ts';
import { readSkillsSh } from './sources/skillssh.ts';
import { readGitHub } from './sources/github.ts';
import { readAwesomeLists, readAnthropic } from './sources/lists.ts';
import { readHackerNews, readStackOverflow } from './sources/discussions.ts';
import { readSkillsMp, readClaudeSkillsHub, readClaudeMarketplaces } from './sources/directories.ts';
import { readAiuxPlayground, type AiuxCache } from './sources/aiuxplayground.ts';

export interface CollectOptions {
  now: Date;
  vercelOidcToken?: string;
  githubToken?: string;
  stackExchangeKey?: string;
  skillsMpKey?: string;
  /** Nơi giữ các trang AI UX Playground đã đọc, để chỉ tải lại trang đã đổi. */
  aiuxCache?: AiuxCache;
}

export interface CollectResult { results: SourceResult[]; missing: { source: string; error: string }[] }

export async function collectAll(fetcher: Fetcher, o: CollectOptions): Promise<CollectResult> {
  const since = Math.floor(o.now.getTime() / 1000) - 24 * 3600;
  const pushedSince = new Date(o.now.getTime() - 90 * 24 * 3600 * 1000).toISOString().slice(0, 10);
  const results = await Promise.all([
    readSkillsSh(fetcher, o.vercelOidcToken),
    readGitHub(fetcher, o.githubToken, pushedSince),
    readAwesomeLists(fetcher),
    readAnthropic(fetcher, o.githubToken),
    readHackerNews(fetcher, since),
    readStackOverflow(fetcher, since, o.stackExchangeKey),
    readSkillsMp(fetcher, o.skillsMpKey),
    readClaudeSkillsHub(fetcher),
    readClaudeMarketplaces(fetcher),
    readAiuxPlayground(fetcher, o.aiuxCache),
  ]);
  return { results, missing: results.filter((r) => r.error).map((r) => ({ source: r.source, error: r.error! })) };
}
