// Đo thử độ dài SKILL.md cho các skill trên bảng mới nhất. Dùng: node scripts/try-size.ts
import { readSkillSizes } from '../src/sources/skillsize.ts';
const res = await fetch('https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/latest.json');
const board = await res.json() as { date: string; skills: { key: string; repo?: string; name: string }[] };
const skills = board.skills.map((s) => ({ key: s.key, repo: s.repo, slug: s.key.split('#')[1] ?? s.name }));
const sizes = await readSkillSizes(fetch, process.env.GITHUB_TOKEN, skills);
let found = 0;
const lines: string[] = [];
for (const s of skills) {
  const z = sizes.get(s.key);
  if (z) found++;
  lines.push(`${s.key}: ${z ? `${z.words} words, ${z.bytes} bytes (${z.path})` : 'not found'}`);
}
console.log(lines.join('\n'));
console.log(`Board ${board.date}: found ${found}/${skills.length}`);
// Ghi kết quả thành ghi chú của lần chạy, để đọc được qua API mà không cần tải log.
if (process.env.GITHUB_ACTIONS) for (let i = 0; i < lines.length; i += 10)
  console.log(`::notice title=sizes ${i + 1}-${Math.min(i + 10, lines.length)} of ${found}/${skills.length} found::${lines.slice(i, i + 10).join('%0A')}`);
