// Lọc an toàn trước khi lên bảng (Vu duyệt 22/12/2026, chỉnh lúc 13:46 cùng ngày:
// "Cái nào mới chưa có lượt tải hay lượt dùng thì vẫn show lên như thường vì đôi khi nó tiềm năng").
//
// Mỗi skill nhận một trong ba kết quả:
// - checked: trang kiểm của skills.sh có đủ Gen Agent Trust Hub, Socket, Snyk và cả ba "pass". Hiện bình thường.
// - unchecked: chưa có kết quả kiểm đủ (chưa có trên skills.sh, chưa ai kiểm, hoặc mới vài bên kiểm và đều pass),
//   và không có dấu hiệu bơm số. Vẫn hiện, app ghi rõ "chưa kiểm an toàn".
// - bỏ: có bên kiểm ghi "warn" hoặc "fail"; hoặc có dấu hiệu bơm số (sources/skillssh.ts) mà không qua đủ 3 lần kiểm;
//   hoặc vừa burst vừa cluster (JFrog ghi một số skill độc vẫn qua cả 3 lần kiểm).
// API: GET https://skills.sh/api/v1/skills/audit/{source}/{skill}; 404 khi chưa bên nào kiểm (skills.sh/docs/api, đọc 22/12/2026).
import type { Fetcher } from './types.ts';
import { getJson } from './util.ts';
import { SKILLS_SH_API } from './sources/skillssh.ts';

export const REQUIRED_AUDITS: { name: string; match: RegExp }[] = [
  { name: 'Gen Agent Trust Hub', match: /agent trust hub/i },
  { name: 'Socket', match: /socket/i },
  { name: 'Snyk', match: /snyk/i },
];

/** pass: đủ 3 bên, đều pass. flagged: có bên warn/fail. partial: có bên kiểm, đều pass, nhưng chưa đủ 3. */
export type AuditVerdict = 'pass' | 'flagged' | 'partial' | 'not-audited' | 'error';
export type SafetyLabel = 'checked' | 'unchecked';

interface Audit { provider?: string; slug?: string; status?: string; summary?: string; auditedAt?: string; riskLevel?: string }

/** Kết quả của một bên kiểm, chép đúng giá trị skills.sh trả về (không suy diễn, không làm tròn). */
export interface AuditResult { provider: string; slug?: string; status: string; summary?: string; auditedAt?: string; riskLevel?: string }

/** Ghi vào latest.json cho từng skill. audited: có ít nhất một bên kiểm. not-audited: skills.sh trả 404.
 *  Không có trường này khi không hỏi được (lỗi mạng, không có trên skills.sh). */
export interface SkillAudit { state: 'audited' | 'not-audited'; results: AuditResult[] }

const str = (v: unknown) => (typeof v === 'string' && v.length ? v : undefined);
const exact = (a: Audit): AuditResult | undefined => {
  const provider = str(a.provider); const status = str(a.status);
  if (!provider || !status) return undefined;
  const r: AuditResult = { provider, status };
  for (const k of ['slug', 'summary', 'auditedAt', 'riskLevel'] as const) { const v = str(a[k]); if (v) r[k] = v; }
  return r;
};

export async function readAudit(fetcher: Fetcher, oidcToken: string, skillsShId: string): Promise<{ verdict: AuditVerdict; audit?: SkillAudit }> {
  const path = skillsShId.split('/').map(encodeURIComponent).join('/');
  try {
    const body = await getJson<{ audits?: Audit[] }>(fetcher, `${SKILLS_SH_API}/audit/${path}`, { authorization: `Bearer ${oidcToken}` });
    const audits = body.audits ?? [];
    const results = audits.map(exact).filter((r): r is AuditResult => !!r);
    const audit: SkillAudit = { state: results.length ? 'audited' : 'not-audited', results };
    const status = (a: Audit) => String(a.status ?? '').toLowerCase();
    if (audits.some((a) => status(a) === 'warn' || status(a) === 'fail')) return { verdict: 'flagged', audit };
    const ok = REQUIRED_AUDITS.every((r) => audits.some((a) => r.match.test(a.provider ?? '') && status(a) === 'pass'));
    return { verdict: ok ? 'pass' : audits.length ? 'partial' : 'not-audited', audit };
  } catch (e) {
    return /HTTP 404/.test(e instanceof Error ? e.message : String(e))
      ? { verdict: 'not-audited', audit: { state: 'not-audited', results: [] } }
      : { verdict: 'error' };
  }
}

export interface SafetyStats {
  /** Số skill đã xét theo thứ tự điểm. */
  considered: number;
  keptChecked: number;
  keptUnchecked: number;
  /** Có cảnh báo warn/fail mới hoặc cảnh báo trước đó chưa được gỡ. */
  droppedFlagged: number;
  /** Có dấu hiệu bơm số mà không qua đủ 3 lần kiểm (hoặc vừa burst vừa cluster). */
  droppedPattern: number;
  /** Trang kiểm lỗi (không phải 404) với skill có trên skills.sh: hiện như chưa kiểm. */
  auditErrors: number;
}

export interface Screenable { key?: string; skillsShId?: string; burst: boolean; cluster: boolean; webSource: boolean }

/** Đi theo thứ tự điểm, giữ skill qua lọc cho tới khi đủ size; hỏi tối đa maxAudits trang kiểm. */
export type AuditObservation = Awaited<ReturnType<typeof readAudit>>;

export async function screen<T extends Screenable>(fetcher: Fetcher, oidcToken: string | undefined, ranked: T[], size: number, maxAudits = 150,
  knownFlags: ReadonlySet<string> = new Set()):
  Promise<{ kept: (T & { safety: SafetyLabel; audit?: SkillAudit })[]; stats: SafetyStats; observations: Map<string, AuditObservation> }> {
  const stats: SafetyStats = { considered: 0, keptChecked: 0, keptUnchecked: 0, droppedFlagged: 0, droppedPattern: 0, auditErrors: 0 };
  const kept: (T & { safety: SafetyLabel; audit?: SkillAudit })[] = [];
  const observations = new Map<string, AuditObservation>();
  for (const s of ranked) {
    if (kept.length >= size) break;
    stats.considered++;
    const pattern = s.burst || s.cluster || s.webSource;
    let v: AuditVerdict = 'not-audited';
    let audit: SkillAudit | undefined;
    if (s.skillsShId && oidcToken) {
      if (!observations.has(s.skillsShId) && observations.size < maxAudits) {
        observations.set(s.skillsShId, await readAudit(fetcher, oidcToken, s.skillsShId));
      }
      const result = observations.get(s.skillsShId);
      if (result) ({ verdict: v, audit } = result);
    }
    if (v === 'error') stats.auditErrors++;
    // Không cho skill đã có cảnh báo quay lại vì thiếu dữ liệu/lỗi mạng. Chỉ đủ 3 pass mới gỡ.
    if (v === 'flagged' || (v !== 'pass' && ((s.key && knownFlags.has(s.key)) || (s.skillsShId && knownFlags.has(s.skillsShId))))) {
      stats.droppedFlagged++; continue;
    }
    if (v === 'pass') {
      if (s.burst && s.cluster) { stats.droppedPattern++; continue; }
      kept.push({ ...s, safety: 'checked', ...(audit ? { audit } : {}) }); stats.keptChecked++; continue;
    }
    if (pattern) { stats.droppedPattern++; continue; }
    kept.push({ ...s, safety: 'unchecked', ...(audit ? { audit } : {}) }); stats.keptUnchecked++;
  }
  return { kept, stats, observations };
}
