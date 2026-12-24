// Chỉ đọc: vì sao mentionCount = 0? Đọc bảng mới nhất, rồi hỏi HN và SO cho 24 giờ trước lúc dựng bảng.
// Dùng: node scripts/try-mentions.ts
import { readHackerNews, readStackOverflow } from '../src/sources/discussions.ts';
const B = 'https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com';
const board = await (await fetch(`${B}/latest.json?x=${Date.now()}`)).json() as {
  date: string; generatedAt: string; missing: { source: string; error: string }[];
  skills: { key: string; repo?: string; discussion: number; mentionCount?: number }[] };
const out: string[] = [];
out.push(`board ${board.date} generated ${board.generatedAt}; missing: ${board.missing.map((m) => `${m.source}: ${m.error}`).join(' | ') || 'none'}`);
out.push(`skills with discussion>0: ${board.skills.filter((s) => s.discussion > 0).length}; with mentionCount>0: ${board.skills.filter((s) => (s.mentionCount ?? 0) > 0).length}`);
const boardRepos = new Set(board.skills.map((s) => s.repo).filter(Boolean));
const since = Math.floor(Date.parse(board.generatedAt) / 1000) - 24 * 3600;
for (const r of [await readHackerNews(fetch, since), await readStackOverflow(fetch, since, process.env.STACKEXCHANGE_KEY)]) {
  const withRepo = r.mentions.filter((m) => m.repos.length > 0);
  const onBoard = withRepo.filter((m) => m.repos.some((x) => boardRepos.has(x)));
  out.push(`${r.source}: error=${r.error ?? 'none'} posts=${r.mentions.length} withGithubLink=${withRepo.length} linkingBoardRepos=${onBoard.length}`);
  for (const m of withRepo.slice(0, 8)) out.push(`  ${m.title.slice(0, 70)} -> ${m.repos.join(',')}`);
  for (const m of r.mentions.filter((m) => m.repos.length === 0).slice(0, 5)) out.push(`  (no repo) ${m.title.slice(0, 70)}`);
}
console.log(out.join('\n'));
if (process.env.GITHUB_ACTIONS) console.log(`::notice title=mentions check::${out.join('%0A')}`);
