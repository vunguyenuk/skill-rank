// Trang riêng cho từng skill (/skill/{chủ}/{kho}/{tên}) và trang "This week" (/week).
// Dựng trên máy chủ, không có JavaScript. Mọi số lấy đúng từ latest.json và history.json, không ước tính.
import type { Board, BoardSkill } from '../board.ts';
import type { History } from '../history.ts';
import {
  AUDIT_NAME, SOURCE_NAME, SOURCE_ORDER, boardDateLabel, change, esc, fieldCell, grouped, hasFailedAudit, jsonLd,
  safeUrl, scoreText, shell, skillLinkLabel, skillPath, stat,
} from './render.ts';

/** Công thức điểm đổi ngày 23/12, nên điểm và hạng trước ngày này không so được với bây giờ. */
export const COMPARABLE_FROM = '2026-12-23';

export interface PageOptions {
  origin: string;
  version?: string;
  indexable?: boolean;
}

const shortDate = (d: string) =>
  new Date(`${d}T00:00:00Z`).toLocaleDateString('en-US', { month: 'short', day: 'numeric', timeZone: 'UTC' });

function ranked(board: Board): { s: BoardSkill; pos: number }[] {
  return board.skills.filter((s) => !hasFailedAudit(s)).map((s, i) => ({ s, pos: i + 1 }));
}

/** Tìm skill theo ba đoạn đường dẫn. Chỉ nhận ký tự an toàn. */
export function findSkill(board: Board, owner: string, repo: string, slug: string): { s: BoardSkill; pos: number } | undefined {
  const seg = /^[A-Za-z0-9._-]{1,100}$/;
  if (![owner, repo, slug].every((x) => seg.test(x) && !/^\.+$/.test(x))) return undefined;
  const want = `/skill/${owner}/${repo}/${slug}`.toLowerCase();
  return ranked(board).find(({ s }) => skillPath(s)?.toLowerCase() === want);
}

const HOW = (n: number) => `<aside class="how">
<h2>How the hot score adds up</h2>
<ul>
<li><strong>Install growth</strong> on skills.sh since yesterday.</li>
<li><strong>Discussion</strong> on Hacker News and Stack Overflow in the last day.</li>
<li><strong>Kept up to date:</strong> days with pull requests in the last 7.</li>
<li><strong>Listed in many places:</strong> how many of ${n} sources list the skill.</li>
</ul>
<p class="muted">Skills that fail a skills.sh safety check are left off the list.</p>
</aside>`;

function trim(text: string, max: number): string {
  const t = text.replace(/\s+/g, ' ').trim();
  if (t.length <= max) return t;
  const cut = t.slice(0, max - 1);
  return `${cut.slice(0, cut.lastIndexOf(' ') > 60 ? cut.lastIndexOf(' ') : cut.length)}…`;
}

export function renderSkillPage(board: Board, history: History | undefined, hit: { s: BoardSkill; pos: number }, o: PageOptions): string {
  const { s, pos } = hit;
  const path = skillPath(s)!;
  const repoLink = s.repo && /^[\w.-]+\/[\w.-]+$/.test(s.repo) ? `https://github.com/${s.repo}` : undefined;
  const link = safeUrl(s.url);
  const growth = s.gainBasis === 'none' ? undefined : `${s.gain > 0 ? '+' : ''}${grouped(Math.round(s.gain))}`;
  const stats = [
    stat(`#${pos}`, 'Rank today'),
    stat(scoreText(s.score), 'Hot score'),
    stat(growth, 'Install growth today'),
    stat(s.installs === undefined ? undefined : grouped(s.installs), 'Total installs'),
    stat(s.stars === undefined ? undefined : grouped(s.stars), 'GitHub stars'),
    stat(grouped(s.prs7d), 'Pull requests, last 7 days'),
    stat(s.size ? `${grouped(s.size.words)} words` : undefined, 'Length when loaded'),
    stat(`${s.sources.length} of ${SOURCE_ORDER.length}`, 'Listed in sources'),
  ].join('');
  const sources = [...s.sources]
    .sort((a, b) => SOURCE_ORDER.indexOf(a) - SOURCE_ORDER.indexOf(b))
    .map((x) => SOURCE_NAME[x])
    .filter(Boolean);
  const audit = s.audit
    ? `<section class="block"><h2>Safety checks on skills.sh</h2><ul class="audit-list">${
        s.audit.results.length
          ? s.audit.results
              .map((r) => {
                const st = String(r.status).toLowerCase();
                return `<li><span>${esc(r.provider)}</span><span class="badge badge-${esc(st)}">${esc(AUDIT_NAME[st] ?? r.status)}</span></li>`;
              })
              .join('')
          : '<li class="muted">Not checked yet</li>'
      }</ul></section>`
    : '<section class="block"><h2>Safety checks on skills.sh</h2><p class="muted">skills.sh has not checked this skill yet.</p></section>';
  const points = history?.skills[s.key] ?? {};
  const days = (history?.days ?? []).filter((d) => d >= COMPARABLE_FROM);
  const trend = days.length
    ? `<section class="block"><h2>On recent boards</h2><table class="mini"><thead><tr><th scope="col">Board</th><th scope="col">Rank</th><th scope="col" class="r">Hot score</th></tr></thead><tbody>${days
        .slice(-7)
        .reverse()
        .map((d) => {
          const p = points[d];
          return `<tr><td>${esc(shortDate(d))}</td><td>${p ? `#${p.rank}` : '<span class="muted">Not on the board</span>'}</td><td class="r">${p ? scoreText(p.score) : ''}</td></tr>`;
        })
        .join('')}</tbody></table></section>`
    : '';
  const owner = (s.repo ?? s.key.split('#')[0]).split('/')[0];
  const siblings = ranked(board).filter(({ s: x }) => x.key !== s.key && (x.repo ?? '').split('/')[0] === owner && skillPath(x)).slice(0, 6);
  const more = siblings.length
    ? `<section class="how more-from"><h2>More from ${esc(owner)} today</h2><ul class="plain">${siblings
        .map(({ s: x, pos: p }) => `<li><a href="${esc(skillPath(x)!)}">${esc(x.name)}</a><span class="muted">#${p} · ${scoreText(x.score)}</span></li>`)
        .join('')}</ul></section>`
    : '';
  const unchecked = s.safety !== 'checked' ? '<span class="badge badge-warn">Not safety-checked</span>' : '';
  const links = [
    link ? `<a href="${esc(link)}" rel="noopener noreferrer nofollow" target="_blank">${skillLinkLabel(link)}</a>` : '',
    repoLink && repoLink !== link ? `<a href="${esc(repoLink)}" rel="noopener noreferrer nofollow" target="_blank">GitHub repo</a>` : '',
  ].filter(Boolean).join('');
  const description = s.description
    ? trim(s.description, 155)
    : `${s.name}${s.repo ? ` by ${s.repo}` : ''}: rank ${pos} on today’s SkillRank board, with install growth, safety checks and where it is listed.`;
  const crumbs = jsonLd({
    '@context': 'https://schema.org',
    '@type': 'BreadcrumbList',
    itemListElement: [
      { '@type': 'ListItem', position: 1, name: 'Today’s board', item: `${o.origin}/` },
      { '@type': 'ListItem', position: 2, name: s.name, item: `${o.origin}${path}` },
    ],
  });
  return shell({
    title: `${s.name} Claude skill: hot score, installs, safety checks · SkillRank`,
    description,
    path,
    origin: o.origin,
    version: o.version,
    indexable: o.indexable !== false,
    data: [crumbs],
    body: `<nav class="crumbs" aria-label="Breadcrumb"><a href="/">Today’s board</a><span aria-hidden="true">/</span><span>${esc(s.name)}</span></nav>
<section class="hero">
<div class="title-row"><h1>${esc(s.name)}</h1>${unchecked}</div>
<p class="lede">${s.repo ? `${esc(s.repo)} · ` : ''}Rank ${pos} on ${esc(boardDateLabel(board.date))}${change(s, board.firstDay) ? ` · ${change(s, board.firstDay)}` : ''}</p>
</section>
<div class="layout">
<article class="board-card pad">
${s.description ? `<p class="desc">${esc(s.description)}</p>` : ''}
<dl class="stats">${stats}</dl>
<section class="block"><h2>Listed in</h2><p class="field-line">${fieldCell(s)}${sources.length ? `<span>${sources.map(esc).join(' · ')}</span>` : ''}</p></section>
${audit}
${trend}
${links ? `<div class="links">${links}</div>` : ''}
</article>
<div class="side">${more}${HOW(SOURCE_ORDER.length)}</div>
</div>`,
  });
}

export interface WeekRow {
  s: BoardSkill;
  pos: number;
  boards: number;
  best: number;
  first?: { day: string; score: number };
}

/** Bảng tuần: skill trên bảng hôm nay, đếm số bảng gần nhất (tối đa 7, từ 23/12) có mặt, hạng cao nhất. */
export function weekRows(board: Board, history: History): { days: string[]; rows: WeekRow[] } {
  const days = history.days.filter((d) => d >= COMPARABLE_FROM).slice(-7);
  const rows = ranked(board).map(({ s, pos }) => {
    const pts = history.skills[s.key] ?? {};
    const on = days.filter((d) => pts[d]);
    const ranks = on.map((d) => pts[d].rank);
    const firstDay = on[0];
    return {
      s,
      pos,
      boards: on.length,
      best: ranks.length ? Math.min(...ranks) : pos,
      first: firstDay && firstDay !== board.date ? { day: firstDay, score: pts[firstDay].score } : undefined,
    };
  });
  rows.sort((a, b) => b.boards - a.boards || a.best - b.best || a.pos - b.pos);
  return { days, rows };
}

export function renderWeek(board: Board, history: History, o: PageOptions): string {
  const { days, rows } = weekRows(board, history);
  const span = days.length > 1 ? `${shortDate(days[0])} to ${shortDate(days[days.length - 1])}` : shortDate(board.date);
  const list = rows
    .map((r) => {
      const path = skillPath(r.s);
      const name = path ? `<a href="${esc(path)}">${esc(r.s.name)}</a>` : esc(r.s.name);
      const delta = r.first ? r.s.score - r.first.score : undefined;
      const deltaText = delta === undefined ? '<span class="muted">New this week</span>' : `<span class="${delta >= 0 ? 'chg-up' : 'chg-down'}">${delta >= 0 ? '+' : '−'}${Math.abs(delta).toFixed(3)}</span> since ${esc(shortDate(r.first!.day))}`;
      return `<tr><th scope="row"><span class="wk-name">${name}</span>${r.s.repo ? `<span class="repo">${esc(r.s.repo)}</span>` : ''}<span class="wk-mob">On ${r.boards} of ${days.length} boards · best #${r.best} · today #${r.pos}</span></th><td>${r.boards} of ${days.length}</td><td>#${r.best}</td><td>#${r.pos}</td><td class="r"><span class="score">${scoreText(r.s.score)}</span><span class="wk-delta">${deltaText}</span></td></tr>`;
    })
    .join('');
  const data = jsonLd({
    '@context': 'https://schema.org',
    '@type': 'ItemList',
    name: `Hot AI agent skills this week (${span})`,
    url: `${o.origin}/week`,
    numberOfItems: rows.length,
    itemListElement: rows.slice(0, 50).map((r, i) => {
      const path = skillPath(r.s);
      return { '@type': 'ListItem', position: i + 1, name: r.s.name, ...(path ? { url: `${o.origin}${path}` } : {}) };
    }),
  });
  return shell({
    title: 'Hot AI agent skills this week · SkillRank',
    description: `How today’s ${rows.length} hot AI agent skills did on the last ${days.length} daily boards (${span}): days on the board, best rank and score change.`,
    path: '/week',
    origin: o.origin,
    version: o.version,
    indexable: o.indexable !== false,
    data: [data],
    body: `<section class="hero">
<h1>This week’s hot agent skills</h1>
<p class="lede">${esc(span)} · how today’s ${rows.length} skills did on the last ${days.length} boards</p>
</section>
<div class="layout">
<section class="board-card pad table-wrap" aria-label="This week">
<table class="week">
<thead><tr><th scope="col">Skill</th><th scope="col">On the board</th><th scope="col">Best rank</th><th scope="col">Today</th><th scope="col" class="r">Hot score today</th></tr></thead>
<tbody>${list}</tbody>
</table>
</section>
<aside class="how"><h2>How this list is ordered</h2><ul><li>Most days on the board first.</li><li>Then the best rank reached.</li><li>Then today’s rank.</li></ul><p class="muted">The score formula changed on Dec 23, so earlier boards are left out.</p></aside>
</div>`,
  });
}

export function renderNotFound(o: PageOptions): string {
  return shell({
    title: 'Not on today’s board · SkillRank',
    description: 'This skill is not on today’s SkillRank board.',
    path: '/',
    origin: o.origin,
    version: o.version,
    indexable: false,
    body: `<section class="hero"><h1>Not on today’s board</h1><p class="lede">This skill isn’t in today’s top list. <a href="/">See today’s board</a></p></section>`,
  });
}
