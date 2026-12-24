// Bản web của bảng SkillRank: trang HTML dựng sẵn trên máy chủ, không có một dòng JavaScript nào gửi xuống trình duyệt.
// Mọi chữ lấy từ latest.json đều được thoát ký tự trước khi ghép vào HTML, và chỉ giữ liên kết https.
// Số trên trang lấy đúng từ bảng (latest.json), không ước lượng.
import type { Board, BoardSkill } from '../board.ts';

export const FIELDS = ['Design', 'Engineering', 'Product', 'Data', 'Writing'] as const;

const SOURCE_NAME: Record<string, string> = {
  'skills.sh': 'skills.sh',
  github: 'GitHub',
  anthropic: 'Anthropic',
  'awesome-list': 'Awesome list',
  hackernews: 'Hacker News',
  stackoverflow: 'Stack Overflow',
  skillsmp: 'SkillsMP',
  'claude-skills-hub': 'Skills Hub',
  'claude-marketplaces': 'Marketplaces',
};
const SOURCE_ORDER = Object.keys(SOURCE_NAME);
const AUDIT_NAME: Record<string, string> = { pass: 'Pass', warn: 'Warn', fail: 'Fail' };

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

/** Như app: tối đa 3 số lẻ, bỏ số 0 thừa ở cuối (9.240 → 9.24). */
export function scoreText(x: number): string {
  let s = x.toFixed(3);
  while (s.includes('.') && (s.endsWith('0') || s.endsWith('.'))) s = s.slice(0, -1);
  return s;
}

const grouped = (n: number) => n.toLocaleString('en-US');

export function hasFailedAudit(s: BoardSkill): boolean {
  return s.audit?.results.some((r) => String(r.status).toLowerCase() === 'fail') ?? false;
}

function boardDateLabel(date: string): string {
  const d = new Date(`${date}T00:00:00Z`);
  if (Number.isNaN(d.getTime())) return esc(date);
  return d.toLocaleDateString('en-US', { weekday: 'long', month: 'long', day: 'numeric', timeZone: 'UTC' });
}

function change(s: BoardSkill, firstDay: boolean): string {
  if (firstDay) return '';
  if (s.isNew || s.rankChange == null) return '<span class="chg chg-new">New</span>';
  if (s.rankChange > 0) return `<span class="chg chg-up"><span aria-hidden="true">▲ </span><span class="sr">Up </span>${s.rankChange}</span>`;
  if (s.rankChange < 0) return `<span class="chg chg-down"><span aria-hidden="true">▼ </span><span class="sr">Down </span>${-s.rankChange}</span>`;
  return '<span class="chg chg-same" aria-label="Same place as yesterday">—</span>';
}

function meta(s: BoardSkill): string {
  const picked = [...s.sources].sort((a, b) => SOURCE_ORDER.indexOf(a) - SOURCE_ORDER.indexOf(b)).slice(0, 2);
  const github = picked.includes('github');
  const ordered = github ? ['github', ...picked.filter((x) => x !== 'github')] : picked;
  const names = ordered.map((x) => SOURCE_NAME[x]).filter(Boolean);
  const field = s.fields[0];
  const parts: string[] = [];
  if (field && (FIELDS as readonly string[]).includes(field)) {
    parts.push(`<span class="field"><span class="dot dot-${esc(field.toLowerCase())}"></span>${esc(field)}</span>`);
  }
  if (names.length) {
    parts.push(`<span class="src">${github ? '<img class="logo" src="/web/github.svg" width="14" height="14" alt="">' : ''}${names.map(esc).join(' · ')}</span>`);
  }
  return parts.join('<span class="sep" aria-hidden="true">·</span>');
}

function stat(value: string | undefined, label: string): string {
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
    link ? `<a href="${esc(link)}" rel="noopener noreferrer nofollow" target="_blank">Skill page</a>` : '',
    repoLink && repoLink !== link ? `<a href="${esc(repoLink)}" rel="noopener noreferrer nofollow" target="_blank">GitHub repo</a>` : '',
  ].filter(Boolean).join('');
  return `<div class="more">${s.description ? `<p class="desc">${esc(s.description)}</p>` : ''}<dl class="stats">${stats}</dl>${audit}${links ? `<div class="links">${links}</div>` : ''}</div>`;
}

function row(s: BoardSkill, position: number, firstDay: boolean): string {
  const publisher = s.repo ?? (s.key.split('/')[0] ? `by ${s.key.split('/')[0]}` : '');
  const fields = s.fields.map((f) => f.toLowerCase()).join(' ');
  const unchecked = s.safety !== 'checked' ? '<span class="badge badge-warn">Not safety-checked</span>' : '';
  return `<li class="row" data-f="${esc(fields)}"><details><summary>
<span class="rank" aria-hidden="true"></span><span class="sr">Rank ${position}. </span>
<span class="body"><span class="name-wrap"><span class="name">${esc(s.name)}</span>${unchecked}</span>
<span class="num"><span class="score">${scoreText(s.score)}</span>${change(s, firstDay)}</span>
${publisher ? `<span class="repo">${esc(publisher)}</span>` : ''}
<span class="meta">${meta(s)}</span></span>
<img class="chev" src="/web/chevron.svg" width="16" height="16" alt="">
</summary>${details(s)}</details></li>`;
}

export interface RenderOptions {
  /** Địa chỉ gốc của trang, dùng cho thẻ canonical. */
  origin: string;
  /** Mã phiên bản gắn sau tệp CSS, để trình duyệt lấy bản mới sau mỗi lần cập nhật. */
  version?: string;
}

export function renderBoard(board: Board, o: RenderOptions): string {
  const skills = board.skills.filter((s) => !hasFailedAudit(s));
  const filters = ['All', ...FIELDS]
    .map((f, i) => {
      const id = `f-${f.toLowerCase()}`;
      return `<input type="radio" name="field" id="${id}" class="fi"${i === 0 ? ' checked' : ''}><label for="${id}" class="chip">${f}</label>`;
    })
    .join('');
  const summary = board.firstDay
    ? `First board today · ${skills.length} skills`
    : `${skills.length} skills · ranked by hot score`;
  return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>SkillRank · Today’s hot AI agent skills</title>
<meta name="description" content="A daily list of AI agent skills for Claude and Codex, ranked by a hot score built from public numbers: install growth, discussion, recent pull requests and how many sources list them.">
<meta name="color-scheme" content="dark light">
<meta name="theme-color" content="#161616" media="(prefers-color-scheme: dark)">
<meta name="theme-color" content="#ffffff" media="(prefers-color-scheme: light)">
<meta name="referrer" content="strict-origin-when-cross-origin">
<link rel="canonical" href="${esc(o.origin)}/">
<link rel="icon" href="/web/icon-64.png" type="image/png">
<link rel="apple-touch-icon" href="/web/apple-touch-icon.png">
<link rel="preload" href="/web/fonts/Geist-Medium.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/web/site.css${o.version ? `?v=${esc(o.version)}` : ''}">
</head>
<body>
<a class="skip" href="#board">Skip to the list</a>
<header class="site">
<div class="wrap bar"><span class="brand"><img src="/web/mark.png" width="28" height="28" alt="">SkillRank</span><span class="when">Updated daily at 00:00 UTC</span></div>
</header>
<main class="wrap">
<section class="hero">
<h1>Today’s hot agent skills</h1>
<p class="lede">${esc(boardDateLabel(board.date))} · ${esc(summary)}</p>
</section>
<section class="board-card" aria-labelledby="board-title">
<h2 id="board-title" class="sr">Board for ${esc(board.date)}</h2>
<div class="chips" role="radiogroup" aria-label="Filter by field">${filters}</div>
<ol id="board" class="board">${skills.map((s, i) => row(s, i + 1, board.firstDay)).join('\n')}</ol>
<p class="empty">No skills in this field today.</p>
</section>
<section class="how">
<h2>How the hot score adds up</h2>
<ul>
<li><strong>Install growth</strong> on skills.sh since yesterday.</li>
<li><strong>Discussion</strong> on Hacker News and Stack Overflow in the last day.</li>
<li><strong>Kept up to date:</strong> days with pull requests in the last 7.</li>
<li><strong>Listed in many places:</strong> how many of ${SOURCE_ORDER.length} sources list the skill.</li>
</ul>
<p class="muted">Skills that fail a skills.sh safety check are left off the list.</p>
</section>
</main>
<footer class="site"><div class="wrap foot"><span>© SkillRank</span><nav><a href="/privacy">Privacy</a><a href="/support">Support</a></nav></div></footer>
</body>
</html>`;
}
