// Bước A3 · gộp trùng: cùng một skill ở nhiều nguồn chỉ còn một dòng.
// Khóa gộp: kho GitHub + tên skill viết thường ("owner/repo#ten-skill").
// Nguồn chỉ biết cả kho (GitHub, Claude Marketplaces) được ghép vào skill khi kho đó chỉ có một skill.
// Kho chứa nhiều skill (ví dụ anthropics/skills) thì mỗi skill một dòng, số sao của kho không cộng vào mức tăng.
import type { Mention, RawSkill, SourceId, SourceResult } from './types.ts';
import type { Field } from './fields.ts';

export interface MergedSkill {
  key: string;
  slug: string;
  name: string;
  repo?: string;
  url: string;
  description?: string;
  sources: SourceId[];
  installs?: number;
  installsHourChange?: number;
  stars?: number;
  /** Nguồn của số sao, để chỉ so sao cùng một nguồn giữa các ngày. */
  starsFrom?: SourceId;
  /** Khóa phụ "owner/repo#*" cho kho chỉ có một skill, để giữ hạng khi tên skill đổi giữa các ngày. */
  aliases: string[];
  /** Kho có nhiều skill: sao và PR là của cả kho, không riêng skill này. */
  repoShared: boolean;
  /** Mã trên skills.sh để hỏi trang kiểm an toàn. */
  skillsShId?: string;
  /** Dấu hiệu bơm số ở skills.sh (xem sources/skillssh.ts). */
  burst: boolean;
  cluster: boolean;
  webSource: boolean;
  /** Ngành do các nguồn ghi (gộp lại), dùng khi từ khóa không gắn được ngành. */
  sourceFields: Field[];
  mentions: Mention[];
}

/** Nguồn chỉ biết cả kho, không biết từng skill. */
const REPO_LEVEL = new Set<SourceId>(['github', 'claude-marketplaces']);
/** Danh sách awesome và trang danh mục: tên do người khác đặt, chỉ ghép khi trùng tên skill, nếu không thì coi như nói về cả kho
 *  (kho chỉ có một skill thì vẫn ghép vào skill đó). */
const SOFT = new Set<SourceId>(['awesome-list', 'skillsmp', 'claude-skills-hub', 'aiuxplayground']);
/** Thứ tự ưu tiên khi lấy tên, mô tả, số sao. */
const NAME_ORDER: SourceId[] = ['skills.sh', 'anthropic', 'skillsmp', 'claude-skills-hub', 'awesome-list', 'aiuxplayground', 'github', 'claude-marketplaces'];
/** Cả kho (không biết từng skill): tên GitHub đặt cho kho đáng tin hơn tên người viết danh sách đặt. */
const REPO_NAME_ORDER: SourceId[] = ['github', 'claude-marketplaces', 'skillsmp', 'claude-skills-hub', 'awesome-list', 'aiuxplayground'];
const STAR_ORDER: SourceId[] = ['github', 'skillsmp', 'claude-skills-hub'];

export function slugOf(name: string): string {
  return name.normalize('NFKD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '');
}

const pick = <T>(entries: RawSkill[], order: SourceId[], get: (e: RawSkill) => T | undefined): T | undefined => {
  for (const src of order) for (const e of entries) if (e.source === src) { const v = get(e); if (v !== undefined && v !== '') return v; }
  return undefined;
};

const shortName = (n: string) => n.includes('/') ? n.slice(n.lastIndexOf('/') + 1) : n;

function build(slug: string, repo: string | undefined, entries: RawSkill[], repoEntries: RawSkill[], repoShared: boolean, wholeRepo = false): MergedSkill {
  const all = [...entries, ...repoEntries];
  const maxOf = (get: (e: RawSkill) => number | undefined) => {
    const vals = entries.map(get).filter((v): v is number => v !== undefined);
    return vals.length ? Math.max(...vals) : undefined;
  };
  const folder = entries.find((e) => e.source === 'anthropic')?.url;
  const starsFrom = pick(all, STAR_ORDER, (e) => (e.metrics.stars !== undefined ? e.source : undefined));
  return {
    key: `${repo ?? '~'}#${slug}`,
    slug,
    name: shortName(pick(all, wholeRepo ? REPO_NAME_ORDER : NAME_ORDER, (e) => e.name) ?? slug),
    repo,
    url: folder ?? (repo ? `https://github.com/${repo}` : all[0].url),
    description: pick(all, NAME_ORDER, (e) => e.description),
    sources: [...new Set(all.map((e) => e.source))],
    installs: maxOf((e) => e.metrics.installs),
    installsHourChange: maxOf((e) => e.metrics.installsHourChange),
    stars: pick(all, STAR_ORDER, (e) => e.metrics.stars),
    starsFrom,
    aliases: repo && !repoShared ? [`${repo}#*`] : [],
    repoShared,
    skillsShId: pick(entries, ['skills.sh', 'anthropic'], (e) => e.skillsShId),
    burst: entries.some((e) => e.burst),
    cluster: entries.some((e) => e.cluster),
    webSource: entries.length > 0 && entries.every((e) => e.webSource),
    sourceFields: [...new Set(all.flatMap((e) => e.fields ?? []))],
    mentions: [],
  };
}

export function mergeSkills(results: SourceResult[]): MergedSkill[] {
  const raws = results.flatMap((r) => r.skills).map((r) => (r.repo ? { ...r, repo: r.repo.toLowerCase() } : r));
  const byRepo = new Map<string, { skills: Map<string, RawSkill[]>; whole: RawSkill[] }>();
  const loose: RawSkill[] = [];
  const groupOf = (repo: string) => {
    if (!byRepo.has(repo)) byRepo.set(repo, { skills: new Map(), whole: [] });
    return byRepo.get(repo)!;
  };

  // 1) Nguồn biết từng skill.
  for (const r of raws) {
    if (REPO_LEVEL.has(r.source) || (SOFT.has(r.source) && r.repo)) continue;
    if (!r.repo) { loose.push(r); continue; }
    const g = groupOf(r.repo);
    const slug = slugOf(r.name);
    if (!slug) continue;
    g.skills.set(slug, [...(g.skills.get(slug) ?? []), r]);
  }
  // 2) Danh sách awesome, trang danh mục: ghép theo tên nếu trùng, không thì nói về cả kho.
  for (const r of raws) {
    if (!SOFT.has(r.source) || !r.repo) continue;
    const g = groupOf(r.repo);
    const slug = slugOf(r.name);
    if (g.skills.has(slug)) g.skills.get(slug)!.push(r);
    else g.whole.push(r);
  }
  // 3) Nguồn chỉ biết cả kho.
  for (const r of raws) if (REPO_LEVEL.has(r.source) && r.repo) groupOf(r.repo).whole.push(r);

  const out: MergedSkill[] = [];
  for (const [repo, g] of byRepo) {
    if (g.skills.size === 0) out.push(build(slugOf(repo.split('/')[1]), repo, g.whole, [], false, true));
    else if (g.skills.size === 1) { const [[slug, entries]] = [...g.skills]; out.push(build(slug, repo, entries, g.whole, false)); }
    else for (const [slug, entries] of g.skills) out.push(build(slug, repo, entries, g.whole.filter((e) => REPO_LEVEL.has(e.source)), true));
  }

  // 4) Skill không có kho: ghép theo tên nếu chỉ có đúng một skill cùng tên, không thì đứng riêng.
  const looseBySlug = new Map<string, RawSkill[]>();
  for (const r of loose) { const s = slugOf(r.name); if (s) looseBySlug.set(s, [...(looseBySlug.get(s) ?? []), r]); }
  for (const [slug, entries] of looseBySlug) {
    const same = out.filter((s) => s.slug === slug);
    if (same.length === 1) {
      const t = same[0];
      t.sources = [...new Set([...t.sources, ...entries.map((e) => e.source)])];
      if (t.stars === undefined) {
        t.stars = pick(entries, STAR_ORDER, (e) => e.metrics.stars);
        t.starsFrom = pick(entries, STAR_ORDER, (e) => (e.metrics.stars !== undefined ? e.source : undefined));
      }
      t.description ??= pick(entries, NAME_ORDER, (e) => e.description);
    } else out.push(build(slug, undefined, entries, [], false));
  }

  attachMentions(out, results.flatMap((r) => r.mentions));
  return out;
}

/** Bài thảo luận nhắc tới kho: tính cho skill của kho; kho nhiều skill thì chỉ tính khi tiêu đề nhắc tên skill. */
function attachMentions(skills: MergedSkill[], mentions: Mention[]) {
  const byRepo = new Map<string, MergedSkill[]>();
  for (const s of skills) if (s.repo) byRepo.set(s.repo, [...(byRepo.get(s.repo) ?? []), s]);
  for (const m of mentions) {
    const title = slugOf(m.title);
    for (const repo of m.repos) {
      const list = byRepo.get(repo) ?? [];
      const hits = list.length === 1 ? list : list.filter((s) => `-${title}-`.includes(`-${s.slug}-`));
      for (const s of hits) if (!s.mentions.some((x) => x.url === m.url)) s.mentions.push(m);
    }
  }
}
