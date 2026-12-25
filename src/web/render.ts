// Bản web của bảng SkillRank: trang HTML dựng sẵn trên máy chủ, không có một dòng JavaScript nào gửi xuống trình duyệt.
// Mọi chữ lấy từ latest.json đều được thoát ký tự trước khi ghép vào HTML, và chỉ giữ liên kết https.
// Số trên trang lấy đúng từ bảng (latest.json), không ước lượng.
import type { Board, BoardSkill } from '../board.ts';

export const FIELDS = ['Design', 'Engineering', 'Product', 'Data', 'Writing'] as const;

export const SOURCE_NAME: Record<string, string> = {
  'skills.sh': 'skills.sh',
  github: 'GitHub',
  anthropic: 'Anthropic',
  'awesome-list': 'Awesome list',
  hackernews: 'Hacker News',
  stackoverflow: 'Stack Overflow',
  skillsmp: 'SkillsMP',
  'claude-skills-hub': 'Skills Hub',
  'claude-marketplaces': 'Marketplaces',
  aiuxplayground: 'AI UX Playground',
};
export const SOURCE_ORDER = Object.keys(SOURCE_NAME);
export const AUDIT_NAME: Record<string, string> = { pass: 'Pass', warn: 'Warn', fail: 'Fail' };

/** Thoát ký tự cho cả nội dung lẫn giá trị thuộc tính. */
export function esc(value: unknown): string {
  return String(value ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

/** Chỉ nhận địa chỉ https hợp lệ; còn lại (javascript:, data:, http:) bỏ hẳn. */
export function safeUrl(value: unknown): string | undefined {
  if (typeof value !== 'string') return undefined;
  try {
    const u = new URL(value);
    return u.protocol === 'https:' ? u.toString() : undefined;
  } catch {
    return undefined;
  }
}

/** Điểm luôn hiện đủ 3 số lẻ (8.770, 8.750). */
export function scoreText(x: number): string {
  return x.toFixed(3);
}

export const grouped = (n: number) => n.toLocaleString('en-US');

export function hasFailedAudit(s: BoardSkill): boolean {
  return s.audit?.results.some((r) => String(r.status).toLowerCase() === 'fail') ?? false;
}

export function boardDateLabel(date: string): string {
  const d = new Date(`${date}T00:00:00Z`);
  if (Number.isNaN(d.getTime())) return esc(date);
  return d.toLocaleDateString('en-US', { weekday: 'long', month: 'long', day: 'numeric', timeZone: 'UTC' });
}

export function change(s: BoardSkill, firstDay: boolean): string {
  if (firstDay) return '';
  if (s.isNew || s.rankChange == null) return '<span class="chg chg-new">New</span>';
  if (s.rankChange > 0) return `<span class="chg chg-up"><span aria-hidden="true">▲ </span><span class="sr">Up </span>${s.rankChange}</span>`;
  if (s.rankChange < 0) return `<span class="chg chg-down"><span aria-hidden="true">▼ </span><span class="sr">Down </span>${-s.rankChange}</span>`;
  // Giữ nguyên hạng thì không hiện gì dưới điểm.
  return '';
}

export function stat(value: string | undefined, label: string): string {
  return `<div class="stat"><dt>${esc(label)}</dt><dd>${value === undefined ? '<span class="muted">—</span>' : esc(value)}</dd></div>`;
}

function details(s: BoardSkill): string {
  const growth = s.gainBasis === 'none' ? undefined : `${s.gain > 0 ? '+' : ''}${grouped(Math.round(s.gain))}`;
  const stats = [
    stat(growth, 'Install growth today'),
    stat(s.installs === undefined ? undefined : grouped(s.installs), 'Total installs'),
    stat(s.stars === undefined ? undefined : grouped(s.stars), 'GitHub stars'),
    stat(grouped(s.prs7d), 'Pull requests, last 7 days'),
    stat(s.size ? `${grouped(s.size.words)} words` : undefined, 'Length when loaded'),
    stat(`${s.sources.length} of ${SOURCE_ORDER.length}`, 'Listed in sources'),
  ].join('');
  let audit = '';
  if (s.audit) {
    const rows = s.audit.results.length
      ? s.audit.results
          .map((r) => {
            const st = String(r.status).toLowerCase();
            return `<li><span>${esc(r.provider)}</span><span class="badge badge-${esc(st)}">${esc(AUDIT_NAME[st] ?? r.status)}</span></li>`;
          })
          .join('')
      : '<li class="muted">Not checked yet</li>';
    audit = `<div class="audit"><p class="cap">Safety checks · skills.sh</p><ul>${rows}</ul></div>`;
  }
  const link = safeUrl(s.url);
  const repoLink = s.repo && /^[\w.-]+\/[\w.-]+$/.test(s.repo) ? `https://github.com/${s.repo}` : undefined;
  const links = [
    skillPath(s) ? `<a class="primary" href="${esc(skillPath(s)!)}">Open full page</a>` : '',
    link ? `<a href="${esc(link)}" rel="noopener noreferrer nofollow" target="_blank">${skillLinkLabel(link)}</a>` : '',
    repoLink && repoLink !== link ? `<a href="${esc(repoLink)}" rel="noopener noreferrer nofollow" target="_blank">GitHub repo</a>` : '',
  ].filter(Boolean).join('');
  return `<div class="more">${s.description ? `<p class="desc">${esc(s.description)}</p>` : ''}<dl class="stats">${stats}</dl>${audit}${links ? `<div class="links">${links}</div>` : ''}</div>`;
}

const fieldOf = (s: BoardSkill) => s.fields.find((f) => (FIELDS as readonly string[]).includes(f));

export function fieldCell(s: BoardSkill): string {
  const f = fieldOf(s);
  return f ? `<span class="field"><span class="dot dot-${esc(f.toLowerCase())}"></span>${esc(f)}</span>` : '';
}

function sourcesCell(s: BoardSkill): string {
  const picked = [...s.sources].sort((a, b) => SOURCE_ORDER.indexOf(a) - SOURCE_ORDER.indexOf(b)).slice(0, 2);
  const github = picked.includes('github');
  const ordered = github ? ['github', ...picked.filter((x) => x !== 'github')] : picked;
  const names = ordered.map((x) => SOURCE_NAME[x]).filter(Boolean);
  if (!names.length) return '';
  return `<span class="src">${github ? '<img class="logo" src="/web/github.svg" width="14" height="14" alt="">' : ''}${names.map(esc).join(' · ')}</span>`;
}

function row(s: BoardSkill, position: number, firstDay: boolean): string {
  const publisher = s.repo ?? (s.key.split('/')[0] ? `by ${s.key.split('/')[0]}` : '');
  const unchecked = s.safety !== 'checked' ? '<span class="badge badge-warn">Not safety-checked</span>' : '';
  return `<li class="row${position === 1 ? ' top' : ''}"><details><summary>
<span class="rank" aria-hidden="true">${String(position).padStart(2, '0')}</span><span class="sr">Rank ${position}. </span>
<span class="who"><span class="name-wrap"><span class="name">${esc(s.name)}</span>${unchecked}</span>${publisher ? `<span class="repo">${esc(publisher)}</span>` : ''}</span>
<span class="c-field">${fieldCell(s)}</span>
<span class="c-src">${sourcesCell(s)}</span>
<span class="num"><span class="score">${scoreText(s.score)}</span><span class="c-chg">${change(s, firstDay)}</span></span>
<img class="chev" src="/web/chevron.svg" width="16" height="16" alt="">
</summary>${details(s)}</details></li>`;
}

export interface RenderOptions {
  /** Địa chỉ gốc dùng cho canonical, sitemap, ảnh chia sẻ (tên miền chạy thật). */
  origin: string;
  /** Mã phiên bản gắn sau tệp CSS, để trình duyệt lấy bản mới sau mỗi lần cập nhật. */
  version?: string;
  /** Chữ người dùng gõ vào ô tìm. */
  q?: string;
  /** Ngành đang lọc (design, engineering…), không có là tất cả. */
  field?: string;
  /** false trên bản xem thử: báo máy tìm kiếm đừng đưa vào kết quả. */
  indexable?: boolean;
}

/** Tìm theo tên skill, kho GitHub (tác giả) và mô tả. Không phân biệt hoa thường. */
export function matches(s: BoardSkill, q: string): boolean {
  const words = q.toLowerCase().split(/\s+/).filter(Boolean);
  if (!words.length) return true;
  const hay = `${s.name} ${s.repo ?? ''} ${s.key} ${s.description ?? ''}`.toLowerCase();
  return words.every((w) => hay.includes(w));
}

export function cleanField(value: string | null | undefined): string | undefined {
  const v = (value ?? '').toLowerCase();
  return FIELDS.find((f) => f.toLowerCase() === v)?.toLowerCase();
}

export function cleanQuery(value: string | null | undefined): string {
  return (value ?? '').replace(/[\u0000-\u001f\u007f]/g, ' ').trim().slice(0, 80);
}

function href(q: string, field?: string): string {
  const p = new URLSearchParams();
  if (q) p.set('q', q);
  if (field) p.set('field', field);
  const qs = p.toString();
  return qs ? `/?${qs}` : '/';
}

export interface ShellOptions {
  title: string;
  description: string;
  /** Đường dẫn trang trên tên miền chạy thật, bắt đầu bằng /. */
  path: string;
  origin: string;
  version?: string;
  indexable: boolean;
  /** Các khối dữ liệu cho máy tìm kiếm (đã thoát ký tự bằng jsonLd). */
  data?: string[];
  body: string;
}

/** Khung chung của mọi trang: thẻ head, SEO, thanh trên và chân trang. */
export function shell(o: ShellOptions): string {
  const og = `${o.origin}/web/og.png`;
  const url = `${o.origin}${o.path}`;
  return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(o.title)}</title>
<meta name="description" content="${esc(o.description)}">
${o.indexable ? '' : '<meta name="robots" content="noindex, follow">\n'}<link rel="canonical" href="${esc(url)}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="SkillRank">
<meta property="og:title" content="${esc(o.title)}">
<meta property="og:description" content="${esc(o.description)}">
<meta property="og:url" content="${esc(url)}">
<meta property="og:image" content="${esc(og)}">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="SkillRank, today’s hot AI agent skills">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="${esc(o.title)}">
<meta name="twitter:description" content="${esc(o.description)}">
<meta name="twitter:image" content="${esc(og)}">
<meta name="color-scheme" content="dark light">
<meta name="theme-color" content="#161616" media="(prefers-color-scheme: dark)">
<meta name="theme-color" content="#ffffff" media="(prefers-color-scheme: light)">
<meta name="referrer" content="strict-origin-when-cross-origin">
<link rel="icon" href="/web/icon-64.png" type="image/png">
<link rel="apple-touch-icon" href="/web/apple-touch-icon.png">
<link rel="preload" href="/web/fonts/Geist-Medium.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/web/site.css${o.version ? `?v=${esc(o.version)}` : ''}">
${(o.data ?? []).join('\n')}
</head>
<body>
<a class="skip" href="#main">Skip to content</a>
<header class="site">
<div class="wrap bar"><a class="brand" href="/"><img src="/web/mark.png" width="28" height="28" alt="">SkillRank</a><nav class="top" aria-label="Pages"><a href="/"${o.path === '/' ? ' aria-current="page"' : ''}>Today</a><a href="/week"${o.path === '/week' ? ' aria-current="page"' : ''}>This week</a></nav></div>
</header>
<main class="wrap" id="main">
${o.body}
</main>
<footer class="site"><div class="wrap foot"><span>© SkillRank · Updated daily at 00:00 UTC</span><nav><a href="/privacy">Privacy</a><a href="/support">Support</a></nav></div></footer>
</body>
</html>`;
}

/** JSON-LD an toàn: không thể thoát khỏi thẻ script, và trình duyệt chỉ coi đây là dữ liệu. */
export function jsonLd(data: unknown): string {
  const json = JSON.stringify(data).replace(/</g, '\\u003c').replace(/>/g, '\\u003e').replace(/&/g, '\\u0026').replace(/\u2028/g, '\\u2028').replace(/\u2029/g, '\\u2029');
  return `<script type="application/ld+json">${json}</script>`;
}

/** Đường dẫn trang riêng của một skill: /skill/{chủ}/{kho}/{tên}. Không có khi khóa không hợp lệ. */
/** Names the skill's own link by where it really goes (the collector gives the skill folder, usually on GitHub). */
export function skillLinkLabel(url: string): string {
  try {
    const host = new URL(url).hostname.replace(/^www\./, '');
    if (host === 'github.com') return 'Skill on GitHub';
    if (host === 'skills.sh') return 'skills.sh page';
  } catch { /* fall through */ }
  return 'Skill page';
}

export function skillPath(s: BoardSkill): string | undefined {
  const [repo, slugRaw] = s.key.split('#');
  const parts = (repo ?? '').split('/');
  const slug = !slugRaw || slugRaw === '*' ? s.name : slugRaw;
  const seg = /^[A-Za-z0-9._-]+$/;
  const ok = (x: string) => seg.test(x) && !/^\.+$/.test(x);
  if (parts.length !== 2 || !parts.every(ok) || !ok(slug)) return undefined;
  return `/skill/${parts[0]}/${parts[1]}/${slug}`;
}

/** Dữ liệu có cấu trúc cho máy tìm kiếm. Không chạy được: trình duyệt coi đây là dữ liệu, CSP vẫn chặn mọi script. */
function itemList(skills: BoardSkill[], o: RenderOptions, date: string): string {
  return jsonLd({
    '@context': 'https://schema.org',
    '@type': 'ItemList',
    name: `Hot AI agent skills for ${date}`,
    url: `${o.origin}/`,
    numberOfItems: skills.length,
    itemListOrder: 'https://schema.org/ItemListOrderDescending',
    itemListElement: skills.slice(0, 50).map((s, i) => {
      const path = skillPath(s);
      return { '@type': 'ListItem', position: i + 1, name: s.name, ...(path ? { url: `${o.origin}${path}` } : {}) };
    }),
  });
}

const TITLE = 'SkillRank · Today’s hot AI agent skills';
const DESCRIPTION = 'A daily list of AI agent skills for Claude, Codex and other agents, ranked by a hot score built from public numbers: install growth, discussion, recent pull requests and how many sources list them.';

export function renderBoard(board: Board, o: RenderOptions): string {
  const all = board.skills.filter((s) => !hasFailedAudit(s));
  const q = cleanQuery(o.q);
  const field = cleanField(o.field);
  const ranked = all.map((s, i) => ({ s, pos: i + 1 }));
  const byQuery = ranked.filter(({ s }) => matches(s, q));
  const shown = field ? byQuery.filter(({ s }) => s.fields.some((f) => f.toLowerCase() === field)) : byQuery;
  const count = (f?: string) => (f ? byQuery.filter(({ s }) => s.fields.some((x) => x.toLowerCase() === f)).length : byQuery.length);
  const chips = [undefined, ...FIELDS.map((f) => f.toLowerCase())]
    .map((f) => {
      const label = f ? FIELDS.find((x) => x.toLowerCase() === f)! : 'All';
      const on = (f ?? '') === (field ?? '');
      return `<a class="chip${on ? ' on' : ''}" href="${esc(href(q, f))}"${on ? ' aria-current="true"' : ''}>${esc(label)}<span class="n">${count(f)}</span></a>`;
    })
    .join('');
  const filtered = Boolean(q || field);
  const fieldName = field ? FIELDS.find((x) => x.toLowerCase() === field) : undefined;
  const resultLine = filtered
    ? `<p class="result">${shown.length} of ${all.length} skills${q ? ` match “${esc(q)}”` : ''}${fieldName ? ` in ${esc(fieldName)}` : ''}<a class="clear" href="/">Clear</a></p>`
    : '';
  const summary = board.firstDay ? `First board today · ${all.length} skills` : `${all.length} skills · ranked by hot score`;
  const indexable = o.indexable !== false && !filtered;
  return shell({
    title: `${q || fieldName ? `${q ? `“${q}”` : fieldName!} · ` : ''}${TITLE}`,
    description: DESCRIPTION,
    path: '/',
    origin: o.origin,
    version: o.version,
    indexable,
    data: [itemList(all, o, board.date)],
    body: `<section class="hero">
<h1>Today’s hot agent skills</h1>
<p class="lede">${esc(boardDateLabel(board.date))} · ${esc(summary)}</p>
</section>
<div class="layout">
<section class="board-card" aria-labelledby="board-title">
<h2 id="board-title" class="sr">Board for ${esc(board.date)}</h2>
<div class="tools">
<form class="search" role="search" method="get" action="/">
<label class="sr" for="q">Search skills</label>
<img class="glass" src="/web/search.svg" width="18" height="18" alt="">
<input id="q" name="q" type="search" value="${esc(q)}" placeholder="Search skills or authors" maxlength="80" autocomplete="off" spellcheck="false" enterkeyhint="search">
${field ? `<input type="hidden" name="field" value="${esc(field)}">` : ''}<button type="submit">Search</button>
</form>
<nav class="chips" aria-label="Filter by field">${chips}</nav>
</div>
${resultLine}
<div class="thead" aria-hidden="true"><span>#</span><span>Skill</span><span>Field</span><span>Listed in</span><span class="r">Hot score</span><span></span></div>
${shown.length ? `<ol id="board" class="board">${shown.map(({ s, pos }) => row(s, pos, board.firstDay)).join('\n')}</ol>` : `<p id="board" class="empty">No skills match. <a href="/">Show all ${all.length} skills</a></p>`}
</section>
<aside class="how">
<h2>How the hot score adds up</h2>
<ul>
<li><strong>Install growth</strong> on skills.sh since yesterday.</li>
<li><strong>Discussion</strong> on Hacker News and Stack Overflow in the last day.</li>
<li><strong>Kept up to date:</strong> days with pull requests in the last 7.</li>
<li><strong>Listed in many places:</strong> how many of ${SOURCE_ORDER.length} sources list the skill.</li>
</ul>
<p class="muted">Skills that fail a skills.sh safety check are left off the list.</p>
</aside>
</div>`,
  });
}
