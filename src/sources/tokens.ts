// Số token thật của skill, đếm bằng công cụ đếm token của Anthropic (messages.count_tokens), không ước lượng.
// Hai số cho mỗi skill:
//  - descriptionTokens: phần tên + mô tả ở đầu SKILL.md, là phần Claude nạp vào mọi cuộc trò chuyện.
//    Chữ được đếm đúng là "name: <name>\ndescription: <description>", lấy từ phần đầu SKILL.md.
//  - skillMdTokens: cả file SKILL.md, là phần Claude nạp khi dùng skill.
// Không có khóa ANTHROPIC_API_KEY, API lỗi hay bị giới hạn lượt: để trống số đó, không đoán.
import type { Fetcher } from '../types.ts';
import { request } from '../util.ts';

/** Mô hình dùng để đếm (Vu chọn, 01/01). Số token khác nhau giữa các mô hình nên ghi kèm trên bảng. */
export const TOKEN_MODEL = 'claude-opus-5-6';

const ENDPOINT = 'https://api.anthropic.com/v1/messages/count_tokens';

/** Khoảng cách giữa hai lượt gọi. Công cụ đếm có giới hạn lượt riêng mỗi phút (bậc thấp nhất 100 lượt/phút);
 *  650 ms giữ dưới ~92 lượt/phút. Đổi được trong test. */
export const tokenPace = { gapMs: 650 };

export interface TokenInput { key: string; name?: string; description?: string; text: string }
export interface TokenCounts { descriptionTokens?: number; skillMdTokens: number }

const sleep = (ms: number) => (ms > 0 ? new Promise((r) => setTimeout(r, ms)) : Promise.resolve());

/** Một lượt hỏi: số input_tokens của một tin nhắn người dùng chứa đúng đoạn chữ. */
async function countMessage(fetcher: Fetcher, apiKey: string, content: string): Promise<number> {
  const res = await request(fetcher, ENDPOINT, {
    method: 'POST',
    headers: {
      'x-api-key': apiKey,
      'anthropic-version': '2023-06-01',
      'content-type': 'application/json',
      'user-agent': 'skillrank-collector',
    },
    body: JSON.stringify({ model: TOKEN_MODEL, messages: [{ role: 'user', content }] }),
  });
  // Không đưa nội dung lỗi ra ngoài: chỉ mã trạng thái, để không lộ gì về khóa.
  if (!res.ok) { await res.body?.cancel().catch(() => {}); throw new Error(`count_tokens HTTP ${res.status}`); }
  const body = (await res.json()) as { input_tokens?: unknown };
  if (typeof body.input_tokens !== 'number' || !Number.isInteger(body.input_tokens)) throw new Error('count_tokens: no input_tokens');
  return body.input_tokens;
}

/** Chữ của phần mô tả được đếm: đúng hai dòng tên và mô tả. Thiếu một trong hai thì không đếm. */
export const descriptionText = (name?: string, description?: string): string | undefined =>
  name && description ? `name: ${name}\ndescription: ${description}` : undefined;

/**
 * Đếm token cho từng skill. Tin nhắn gửi đi có thêm phần khung cố định (vai trò, ký hiệu mở/đóng lượt),
 * nên mỗi lần chạy đếm thêm một tin nhắn một ký tự "a" làm mốc:
 *   khung = count("a") − 1   (chữ "a" là đúng 1 token)
 *   token của đoạn chữ = count(đoạn chữ) − khung
 * Mốc lỗi thì bỏ cả lần đếm; một skill lỗi thì bỏ skill đó (hoặc chỉ phần lỗi), các skill khác vẫn đếm.
 */
export async function readTokenCounts(fetcher: Fetcher, apiKey: string | undefined, items: TokenInput[], deadline = Infinity): Promise<{ counts: Map<string, TokenCounts>; error?: string }> {
  const counts = new Map<string, TokenCounts>();
  if (!apiKey) return { counts, error: 'missing ANTHROPIC_API_KEY: token counts left empty' };
  if (items.length === 0) return { counts };
  // Hàm chạy hằng ngày có tối đa 300 giây. Trước MỌI lượt gọi đều xem còn giờ không: một lượt xấu nhất
  // mất ~33 giây (15 giây chờ + 3 giây nghỉ + 15 giây thử lại), nên hạn chót phải cách 300 giây đủ xa (board.ts đặt 240 giây).
  const outOfTime = () => Date.now() >= deadline;
  if (outOfTime()) return { counts, error: `${items.length} skill(s) not counted: out of time` };
  let framing: number;
  try {
    framing = (await countMessage(fetcher, apiKey, 'a')) - 1;
  } catch (e) {
    return { counts, error: (e as Error).message };
  }
  class OutOfTime extends Error {}
  const exact = async (content: string) => {
    if (outOfTime()) throw new OutOfTime();
    await sleep(tokenPace.gapMs);
    if (outOfTime()) throw new OutOfTime();
    return (await countMessage(fetcher, apiKey, content)) - framing;
  };
  let failures = 0;
  let lastError: string | undefined;
  let skipped = 0;
  for (let i = 0; i < items.length; i++) {
    const it = items[i];
    // Quá hạn thì dừng ngay, tính mọi lượt còn lại là bỏ qua (không ngủ thêm cho từng skill còn lại).
    const stop = (pending: number) => { skipped += pending; };
    let skillMdTokens: number;
    try {
      skillMdTokens = await exact(it.text);
    } catch (e) {
      if (e instanceof OutOfTime) { stop(items.length - i); break; }
      failures++; lastError = (e as Error).message;
      continue;
    }
    const entry: TokenCounts = { skillMdTokens };
    const desc = descriptionText(it.name, it.description);
    let timedOut = false;
    if (desc) {
      try { entry.descriptionTokens = await exact(desc); } catch (e) {
        if (e instanceof OutOfTime) timedOut = true; else { failures++; lastError = (e as Error).message; }
      }
    }
    counts.set(it.key, entry);
    if (timedOut) { stop(1 + (items.length - i - 1)); break; }
  }
  const problems = [
    ...(failures > 0 ? [`${failures} token count(s) failed, last: ${lastError}`] : []),
    ...(skipped > 0 ? [`${skipped} count(s) skipped: out of time`] : []),
  ];
  return problems.length > 0 ? { counts, error: problems.join('; ') } : { counts };
}
