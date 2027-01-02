// Bước A5 · chạy mỗi ngày 7:00 giờ Việt Nam trên Vercel (hàm riêng, không có địa chỉ công khai; chỉ lịch của Vercel gọi được).
// Mã skills.sh (OIDC) do Vercel cấp sẵn. Biến môi trường thêm (không bắt buộc): GITHUB_TOKEN, STACKEXCHANGE_KEY, SKILLSMP_KEY,
// ANTHROPIC_API_KEY (đếm token SKILL.md; khóa không bao giờ được in ra log).
import { handleSchedule } from '@vercel/schedules';
import { getVercelOidcToken } from '@vercel/oidc';
import { put, list, del } from '@vercel/blob';
import { runDaily } from '../src/daily.ts';
import { blobStore, blobJson } from '../src/blob-store.ts';
import type { AiuxPage } from '../src/sources/aiuxplayground.ts';
import type { SkillVersions } from '../src/versions.ts';

export const POST = handleSchedule(async (meta) => {
  const githubToken = process.env.GITHUB_TOKEN || undefined;
  const store = blobStore({ put, list, del });
  const board = await runDaily(fetch, store, {
    now: new Date(),
    vercelOidcToken: await getVercelOidcToken().catch(() => undefined),
    githubToken,
    stackExchangeKey: process.env.STACKEXCHANGE_KEY || undefined,
    skillsMpKey: process.env.SKILLSMP_KEY || undefined,
    anthropicKey: process.env.ANTHROPIC_API_KEY || undefined,
    // Sổ phiên bản SKILL.md: chỉ thêm dòng khi nội dung đổi, không xoá (src/versions.ts).
    versions: blobJson<SkillVersions>({ put, list, del }, 'history/skill-versions.json', fetch, true),
    // Trang AI UX Playground đã đọc hôm trước: chỉ tải lại trang có ngày cập nhật mới trong sitemap.
    aiuxCache: blobJson<Record<string, AiuxPage>>({ put, list, del }, 'cache/aiuxplayground.json'),
    // GitHub cho 30 lượt tìm mỗi phút khi có mã (10 khi không): 4 lượt cho chủ đề, phần còn lại cho PR.
    prTop: githubToken ? 20 : 5,
  });
  console.log(JSON.stringify({ run: meta.executionId, date: board.date, skills: board.skills.length,
    comparedTo: board.comparedTo, safety: board.safety, kitRepos: board.skills.filter((x) => /-kit$/.test(x.repo ?? '')).length, unchecked: board.skills.filter((x) => x.safety === 'unchecked').length, sized: board.skills.filter((x) => x.size).length, tokenCounted: board.skills.filter((x) => x.skillMdTokens !== undefined).length, scoreFormula: board.scoreFormula, coverage: board.coverage?.length ?? 0, maintenanceKnown: board.skills.filter((x) => x.maintenance?.status === 'known').length, missing: board.missing.map((m) => `${m.source}: ${m.error}`) }));
});
