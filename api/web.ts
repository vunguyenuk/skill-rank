// Bản web của bảng SkillRank (trang "/"). Đọc latest.json mà bộ gom đăng mỗi sáng, dựng HTML trên máy chủ.
// Không gửi JavaScript xuống trình duyệt; các header bảo vệ (CSP, HSTS, chống nhúng khung…) đặt trong vercel.json.
import { renderBoard } from '../src/web/render.ts';
import { siteOrigin, isProduction } from '../src/web/site.ts';
import { isBlockedAgent } from '../src/web/guard.ts';
import type { Board } from '../src/board.ts';

const LATEST = 'https://6ehhzwmt0h9hljov.public.blob.vercel-storage.com/latest.json';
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
    return new Response(renderBoard(board, {
      origin: siteOrigin(url.origin),
      version: (process.env.VERCEL_GIT_COMMIT_SHA ?? '').slice(0, 8) || undefined,
      q: url.searchParams.get('q') ?? undefined,
      field: url.searchParams.get('field') ?? undefined,
      indexable: isProduction(),
    }), {
      status: 200,
      headers: { ...HTML, 'cache-control': 'private, max-age=300' },
    });
  } catch (e) {
    console.error(JSON.stringify({ web: 'load-failed', error: String(e) }));
    return new Response(
      '<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>SkillRank</title><link rel="stylesheet" href="/web/site.css"></head><body><main class="wrap"><section class="hero"><h1>Today’s board isn’t ready</h1><p class="lede">Please try again in a few minutes.</p></section></main></body></html>',
      { status: 503, headers: { ...HTML, 'cache-control': 'no-store', 'retry-after': '300' } },
    );
  }
}
