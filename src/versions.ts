// Phiên bản SKILL.md (kế hoạch 01/01, bảng "Phiên bản"): mỗi lần nội dung SKILL.md đổi thì lưu thêm một dòng,
// không sửa và không xoá dòng cũ. Dòng gồm dấu vân tay nội dung, ngày thấy lần đầu, số token và dấu hiệu của bản đó.
// Lưu ở Vercel Blob: history/skill-versions.json (đọc lúc bắt đầu chạy, ghi sau khi bảng đã đăng).
import type { SignalKind } from './sources/signals.ts';

export interface SkillVersion {
  fingerprint: string;
  /** Ngày (giờ Việt Nam) lần đầu thấy nội dung này. */
  firstSeen: string;
  /** Đường dẫn SKILL.md lúc thấy bản này. */
  path: string;
  descriptionTokens?: number;
  skillMdTokens?: number;
  /** Mô hình đã dùng để đếm token của bản này. */
  tokenModel?: string;
  /** Số dòng khớp theo từng loại dấu hiệu trong bản này. */
  signalCounts?: Partial<Record<SignalKind, number>>;
  /** `allowed-tools` ghi trong phần đầu SKILL.md của bản này (đúng chữ tác giả); không có khi chưa đọc được. */
  allowedTools?: string[];
}

/** Theo mã skill ổn định (xem skillIdOf trong board.ts): các bản theo thứ tự thấy, cũ trước. */
export type SkillVersions = Record<string, SkillVersion[]>;

export interface SeenVersion {
  skillId: string;
  fingerprint: string;
  path: string;
  descriptionTokens?: number;
  skillMdTokens?: number;
  tokenModel?: string;
  signalCounts?: Partial<Record<SignalKind, number>>;
  allowedTools?: string[];
}

/** Bản đang có của skill theo dấu vân tay, nếu đã thấy trước đây. */
export function knownVersion(versions: SkillVersions, skillId: string, fingerprint: string): SkillVersion | undefined {
  return versions[skillId]?.find((v) => v.fingerprint === fingerprint);
}

/**
 * Ghép các bản thấy hôm nay vào sổ. Không đổi dòng cũ, chỉ thêm dòng mới khi dấu vân tay chưa có.
 * Ngoại lệ duy nhất: dòng cũ thiếu số token (hôm đó chưa đếm được, cả file hay phần mô tả) thì điền số hôm nay của đúng bản đó.
 */
export function recordVersions(previous: SkillVersions, seen: SeenVersion[], today: string): { versions: SkillVersions; firstSeen: Map<string, string>; added: number } {
  const versions: SkillVersions = structuredClone(previous);
  const firstSeen = new Map<string, string>();
  let added = 0;
  for (const s of seen) {
    const list = versions[s.skillId] ?? (versions[s.skillId] = []);
    const old = list.find((v) => v.fingerprint === s.fingerprint);
    if (old) {
      if (old.skillMdTokens === undefined && s.skillMdTokens !== undefined) {
        old.skillMdTokens = s.skillMdTokens;
        if (s.descriptionTokens !== undefined) old.descriptionTokens = s.descriptionTokens;
        if (s.tokenModel) old.tokenModel = s.tokenModel;
      } else if (old.descriptionTokens === undefined && s.descriptionTokens !== undefined && (!old.tokenModel || old.tokenModel === s.tokenModel)) {
        old.descriptionTokens = s.descriptionTokens;
      }
      firstSeen.set(s.skillId, old.firstSeen);
      continue;
    }
    list.push({
      fingerprint: s.fingerprint, firstSeen: today, path: s.path,
      ...(s.skillMdTokens !== undefined ? { skillMdTokens: s.skillMdTokens } : {}),
      ...(s.descriptionTokens !== undefined ? { descriptionTokens: s.descriptionTokens } : {}),
      ...(s.tokenModel ? { tokenModel: s.tokenModel } : {}),
      ...(s.signalCounts ? { signalCounts: s.signalCounts } : {}),
      ...(s.allowedTools ? { allowedTools: s.allowedTools } : {}),
    });
    firstSeen.set(s.skillId, today);
    added++;
  }
  return { versions, firstSeen, added };
}
