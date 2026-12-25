// Bản web của bảng SkillRank (trang "/"). Đọc latest.json mà bộ gom đăng mỗi sáng, dựng HTML trên máy chủ.
// Không gửi JavaScript xuống trình duyệt; các header bảo vệ (CSP, HSTS, chống nhúng khung…) đặt trong vercel.json.
import { renderBoard } from '../src/web/render.ts';
import { findSkill, renderNotFound, renderSkillPage, renderWeek } from '../src/web/pages.ts';
import type { History } from '../src/history.ts';
import { siteOrigin, isProduction } from '../src/web/site.ts';
import { isBlockedAgent } from '../src/web/guard.ts';
import type { Board } from '../src/board.ts';

const LATEST = 'https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/latest.json';
const HISTORY = 'https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/history.json';
const KEEP_MS = 10 * 60 * 1000;

// Giữ bảng trong bộ nhớ của hàm 10 phút để không gọi Blob mỗi lượt xem.
let cached: { at: number; board: Board } | undefined;

async function loadBoard(): Promise<Board> {
  if (cached && Date.now() - cached.at < KEEP_MS) return cached.board;
  const res = await fetch(LATEST, { headers: { accept: 'application/json' } });
  if (!res.ok) {
    if (cached) return cached.board;
    throw new Error(`latest.json ${res.status}`);
  }
  const board = (await res.json()) as Board;
  if (!board || typeof board.date !== 'string' || !Array.isArray(board.skills)) {
    if (cached) return cached.board;
    throw new Error('latest.json has an unexpected shape');
  }
  cached = { at: Date.now(), board };
  return board;
}

let cachedHistory: { at: number; history: History } | undefined;

/** history.json cho trang tuần và bảng hạng gần đây. Không lấy được thì trả undefined, trang vẫn hiện phần còn lại. */
async function loadHistory(): Promise<History | undefined> {
  if (cachedHistory && Date.now() - cachedHistory.at < KEEP_MS) return cachedHistory.history;
  try {
    const res = await fetch(HISTORY, { headers: { accept: 'application/json' } });
    if (!res.ok) return cachedHistory?.history;
    const history = (await res.json()) as History;
    if (!history || !Array.isArray(history.days) || typeof history.skills !== 'object') return cachedHistory?.history;
    cachedHistory = { at: Date.now(), history };
    return history;
  } catch {
    return cachedHistory?.history;
  }
}

const HTML = { 'content-type': 'text/html; charset=utf-8' };

export async function GET(request: Request): Promise<Response> {
  const ua = request.headers.get('user-agent') ?? '';
  if (isBlockedAgent(ua)) {
    return new Response('Automated access is not allowed.', {
      status: 403,
      headers: { 'content-type': 'text/plain; charset=utf-8', 'cache-control': 'no-store' },
    });
  }
  const url = new URL(request.url);
  try {
    const board = await loadBoard();
    const opts = {
      origin: siteOrigin(url.origin),
      version: (process.env.VERCEL_GIT_COMMIT_SHA ?? '').slice(0, 8) || undefined,
      indexable: isProduction(),
    };
    const view = url.searchParams.get('view');
    const ok = (html: string, status = 200) =>
      new Response(html, { status, headers: { ...HTML, 'cache-control': status === 200 ? 'private, max-age=300' : 'no-store' } });
    if (view === 'skill') {
      const hit = findSkill(board, url.searchParams.get('o') ?? '', url.searchParams.get('r') ?? '', url.searchParams.get('s') ?? '');
      if (!hit) return ok(renderNotFound(opts), 404);
      return ok(renderSkillPage(board, await loadHistory(), hit, opts));
    }
    if (view === 'week') {
      const history = await loadHistory();
      if (!history) throw new Error('history.json unavailable');
      return ok(renderWeek(board, history, opts));
    }
    return ok(renderBoard(board, { ...opts, q: url.searchParams.get('q') ?? undefined, field: url.searchParams.get('field') ?? undefined }));
  } catch (e) {
    console.error(JSON.stringify({ web: 'load-failed', error: String(e) }));
    return new Response(
      '<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>SkillRank</title><link rel="stylesheet" href="/web/site.css"></head><body><main class="wrap"><section class="hero"><h1>Today’s board isn’t ready</h1><p class="lede">Please try again in a few minutes.</p></section></main></body></html>',
      { status: 503, headers: { ...HTML, 'cache-control': 'no-store', 'retry-after': '300' } },
    );
  }
}
