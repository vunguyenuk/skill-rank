// Chạy thử bảng một lần, in 10 skill đầu. Dùng: node scripts/try-board.ts [số kho hỏi PR]
import { buildBoard } from '../src/board.ts';
const board = await buildBoard(fetch, { now: new Date(), githubToken: process.env.GITHUB_TOKEN, prTop: Number(process.argv[2] ?? 5) });
console.log(`Ngày ${board.date} · ngày đầu: ${board.firstDay} · ${board.skills.length} skill`);
for (const s of board.skills.slice(0, 10))
  console.log(`${String(s.rank).padStart(2)}. ${s.name} (${s.repo}) · ngành: ${s.fields.join(', ') || '-'} · sao ${s.stars ?? '-'} · PR 7 ngày ${s.prs7d}/${s.prDays7d} ngày · nguồn ${s.sources.join('+')} · điểm ${s.score}`);
const design = board.skills.filter((s) => s.fields.includes('Design'));
console.log(`Design: ${design.length} skill trong 50 đầu, ví dụ: ${design.slice(0, 5).map((s) => s.name).join(', ')}`);
for (const m of board.missing) console.log('Thiếu', m.source, '→', m.error.slice(0, 120));
