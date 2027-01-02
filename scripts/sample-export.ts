// Xuất mẫu để đối chiếu bằng tay (cửa giai đoạn 3 trong kế hoạch 01/01): N skill đầu của bảng đang đăng,
// mỗi con số kèm link nguồn gốc. Chạy ở máy có mạng (không cần mã skills.sh):
//   node --experimental-strip-types scripts/sample-export.ts [số skill=20] > sample.json
// - Lượt cài, mức tăng, kết quả quét: lấy từ latest.json đang đăng (bộ gom đọc từ skills.sh lúc generatedAt).
// - Duy trì, repo_stars, dấu vân tay và dấu hiệu SKILL.md: đọc trực tiếp từ GitHub lúc chạy script này, bằng đúng code của bộ gom.
// - Số token: cần ANTHROPIC_API_KEY; không có thì để trống kèm lý do.
import { readSkillSizes } from '../src/sources/skillsize.ts';
import { maintenanceOf, readRepoFacts } from '../src/sources/repofacts.ts';
import { readTokenCounts, TOKEN_MODEL } from '../src/sources/tokens.ts';
import { SHOWN_SCANNERS, skillIdOf, type Board } from '../src/board.ts';

const LATEST = 'https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/latest.json';
const n = Number(process.argv[2] ?? 20);
const now = new Date();
const board = (await (await fetch(`${LATEST}?v=${Date.now()}`)).json()) as Board;
const top = board.skills.slice(0, n);
const gh = process.env.GITHUB_TOKEN || undefined;

const sizes = await readSkillSizes(fetch, gh, top.map((s) => ({ key: s.key, repo: s.repo, slug: s.key.split('#')[1] })));
const facts = await readRepoFacts(fetch, gh, top.map((s) => ({ key: s.key, repo: s.repo, path: sizes.get(s.key)?.path })), 4, now);
const tokens = await readTokenCounts(fetch, process.env.ANTHROPIC_API_KEY || undefined, top.flatMap((s) => {
  const z = sizes.get(s.key);
  return z?.text !== undefined ? [{ key: s.key, name: z.frontName, description: z.description, text: z.text }] : [];
}));

const out = top.map((s) => {
  const slug = s.key.split('#')[1];
  const z = sizes.get(s.key);
  const f = facts.get(s.key);
  const t = tokens.counts.get(s.key);
  const skillsShPage = s.repo ? `https://skills.sh/${s.repo}/${slug}` : undefined;
  return {
    rank: s.rank,
    skillId: skillIdOf(s.repo, z?.path, slug),
    name: s.name,
    installs: { value: s.installs ?? null, at: board.date, source: skillsShPage ?? null, from: `latest.json generatedAt ${board.generatedAt}` },
    installGain24h: { value: s.gain, basis: s.gainBasis, comparedTo: board.comparedTo },
    hotScore: { formula: 'hot-v2', value: Math.round(Math.log1p(s.gain) * 1000) / 1000, oldFormulaValue: s.score },
    scans: {
      results: (s.audit?.results ?? []).filter((r) => SHOWN_SCANNERS.some((x) => x.match.test(r.provider)))
        .map(({ provider, status, auditedAt }) => ({ provider, status, auditedAt: auditedAt ?? null })),
      notShownOnPage: (s.audit?.results ?? []).filter((r) => !SHOWN_SCANNERS.some((x) => x.match.test(r.provider)))
        .map(({ provider, status, auditedAt }) => ({ provider, status, auditedAt: auditedAt ?? null })),
      source: skillsShPage ?? null },
    maintenance: maintenanceOf(s.repo, z?.path, f, now.toISOString()),
    repo_stars: f?.repoStars !== undefined ? { value: f.repoStars, at: now.toISOString(), source: `https://github.com/${s.repo}` } : { value: null, reason: 'GitHub repository could not be read' },
    skillMd: z ? { path: z.path, fingerprint: z.fingerprint, source: `https://github.com/${s.repo}/blob/HEAD/${z.path}` } : { value: null, reason: 'SKILL.md not found' },
    signals: z?.signals ? { counts: z.signals.counts, hits: z.signals.hits, files: z.signals.files } : null,
    tokens: t ? { descriptionTokens: t.descriptionTokens ?? null, skillMdTokens: t.skillMdTokens, model: TOKEN_MODEL }
      : { value: null, reason: tokens.error ?? 'not counted' },
  };
});
console.log(JSON.stringify({ boardDate: board.date, generatedAt: board.generatedAt, exportedAt: now.toISOString(), skills: out }, null, 2));
