// Lọc an toàn trước khi lên bảng (Vu duyệt 22/12/2026).
// Một skill chỉ lên bảng khi:
// 1) không bị đánh dấu nghi ngờ (lượt cài trong giờ bằng tổng, hoặc không có tổng — xem sources/skillssh.ts), và
// 2) trang kiểm an toàn của skills.sh có đủ 3 bên Gen Agent Trust Hub, Socket, Snyk và cả 3 đều "pass".
// API: GET https://skills.sh/api/v1/skills/audit/{source}/{skill}; 404 khi chưa bên nào kiểm (tài liệu skills.sh/docs/api, đọc 22/12/2026).
// Skill không có trên skills.sh thì không có kết quả kiểm, nên không lên bảng.
import type { Fetcher } from './types.ts';
import { getJson } from './util.ts';
import { SKILLS_SH_API } from './sources/skillssh.ts';

export const REQUIRED_AUDITS: { name: string; match: RegExp }[] = [
  { name: 'Gen Agent Trust Hub', match: /agent trust hub/i },
  { name: 'Socket', match: /socket/i },
  { name: 'Snyk', match: /snyk/i },
];

export type AuditVerdict = 'pass' | 'not-pass' | 'not-audited' | 'error';

interface Audit { provider?: string; status?: string }

export async function readAudit(fetcher: Fetcher, oidcToken: string, skillsShId: string): Promise<AuditVerdict> {
  const path = skillsShId.split('/').map(encodeURIComponent).join('/');
  try {
    const body = await getJson<{ audits?: Audit[] }>(fetcher, `${SKILLS_SH_API}/audit/${path}`, { authorization: `Bearer ${oidcToken}` });
    const audits = body.audits ?? [];
    const ok = REQUIRED_AUDITS.every((r) => audits.some((a) => r.match.test(a.provider ?? '') && String(a.status).toLowerCase() === 'pass'));
    return ok ? 'pass' : 'not-pass';
  } catch (e) {
    return /HTTP 404/.test(e instanceof Error ? e.message : String(e)) ? 'not-audited' : 'error';
  }
}

export interface SafetyStats {
  /** Số skill đã xét theo thứ tự điểm. */
  considered: number;
  droppedSuspect: number;
  droppedNotOnSkillsSh: number;
  droppedNotAudited: number;
  droppedNotPass: number;
  droppedAuditError: number;
  kept: number;
}

export interface Screenable { skillsShId?: string; suspect: boolean }

/** Đi theo thứ tự điểm, giữ skill qua lọc cho tới khi đủ size, hỏi tối đa maxAudits trang kiểm. */
export async function screen<T extends Screenable>(fetcher: Fetcher, oidcToken: string | undefined, ranked: T[], size: number, maxAudits = 150):
  Promise<{ kept: T[]; stats: SafetyStats }> {
  const stats: SafetyStats = { considered: 0, droppedSuspect: 0, droppedNotOnSkillsSh: 0, droppedNotAudited: 0, droppedNotPass: 0, droppedAuditError: 0, kept: 0 };
  const kept: T[] = [];
  let asked = 0;
  for (const s of ranked) {
    if (kept.length >= size || asked >= maxAudits) break;
    stats.considered++;
    if (s.suspect) { stats.droppedSuspect++; continue; }
    if (!s.skillsShId || !oidcToken) { stats.droppedNotOnSkillsSh++; continue; }
    asked++;
    const v = await readAudit(fetcher, oidcToken, s.skillsShId);
    if (v === 'pass') kept.push(s);
    else if (v === 'not-audited') stats.droppedNotAudited++;
    else if (v === 'not-pass') stats.droppedNotPass++;
    else stats.droppedAuditError++;
  }
  stats.kept = kept.length;
  return { kept, stats };
}
