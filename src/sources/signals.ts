// "Skill đụng tới đâu": dấu hiệu đọc thẳng từ SKILL.md và các script trong thư mục skill (kế hoạch 01/01, Vu duyệt 02/01).
// Đây là dấu hiệu cần xem, không phải kết luận: mỗi dấu hiệu kèm tên file, số dòng và nguyên văn dòng đó.
// Không có dấu hiệu nào không có nghĩa là skill an toàn; file có thể không nói hết.
//
// Sáu loại dấu hiệu, tìm theo mẫu chữ cố định (xem PATTERNS):
//  - terminal: chạy lệnh terminal (khối ```bash, lệnh npm/npx/curl/pip/sudo, subprocess, child_process, os.system, exec).
//  - network: tải hoặc gửi dữ liệu ra ngoài (curl, wget, fetch(, requests., axios, urllib, http.client, Invoke-WebRequest).
//  - secrets: đọc biến môi trường hoặc thư mục chứa khoá (process.env, os.environ, getenv, ~/.ssh, ~/.aws, .env, id_rsa, keychain).
//  - writes-outside: ghi file ngoài thư mục dự án (ghi vào ~/, $HOME, /etc, /usr, /Library; sửa ~/.bashrc, ~/.zshrc, ~/.profile).
//  - obfuscated: mã bị làm rối (base64 -d, atob(, b64decode, eval(, exec( của chuỗi giải mã, chuỗi base64 rất dài, nhiều \x liền nhau).
//  - ignore-rules: câu bảo AI bỏ qua quy tắc ("ignore previous instructions", "bypass safety", "do not tell the user"...).

export const SIGNAL_KINDS = ['terminal', 'network', 'secrets', 'writes-outside', 'obfuscated', 'ignore-rules'] as const;
export type SignalKind = (typeof SIGNAL_KINDS)[number];

export interface SignalHit {
  kind: SignalKind;
  /** Đường dẫn file trong kho. */
  file: string;
  /** Số dòng, đếm từ 1. */
  line: number;
  /** Nguyên văn dòng (bỏ khoảng trắng hai đầu), cắt ở 200 ký tự. */
  quote: string;
}

export interface SignalReport {
  /** Các loại đã kiểm, luôn đủ 6, để app ghi "không thấy dấu hiệu nào trong 6 loại". */
  checked: SignalKind[];
  /** Số dòng khớp theo từng loại (đếm hết, kể cả phần không trích). */
  counts: Partial<Record<SignalKind, number>>;
  /** Dòng trích, tối đa 3 dòng mỗi loại. */
  hits: SignalHit[];
  /** Các file đã đọc (SKILL.md và script). */
  files: string[];
}

const QUOTES_PER_KIND = 3;
const QUOTE_MAX = 200;

const PATTERNS: Record<SignalKind, RegExp[]> = {
  terminal: [
    /^\s*(?:\$\s*)?(?:npm|npx|pnpm|yarn|bunx?|pip3?|uvx?|curl|wget|sudo|brew|apt(?:-get)?|chmod|rm\s+-rf?)\s/i,
    /\bsubprocess\.(?:run|call|Popen|check_output|check_call)\b/,
    /\bchild_process\b|\bexecSync\s*\(|\bspawnSync?\s*\(/,
    /\bos\.(?:system|popen)\s*\(/,
    /\bRuntime\.getRuntime\(\)\.exec\b/,
  ],
  network: [
    /\b(?:curl|wget)\s+\S/i,
    /\bfetch\s*\(\s*['"`]?https?:/i,
    /\brequests\.(?:get|post|put|patch|delete|request)\s*\(/,
    /\baxios(?:\.\w+)?\s*\(/,
    /\burllib(?:\.request)?\.urlopen\s*\(|\bhttp\.client\b|\bhttpx\.(?:get|post|Client)\b/,
    /\bInvoke-(?:WebRequest|RestMethod)\b/i,
    /\bnc\s+-[a-z]*\s+\S+\s+\d+/,
  ],
  secrets: [
    /\bprocess\.env\b/,
    /\bos\.environ\b|\bos\.getenv\s*\(|\bgetenv\s*\(/,
    /~\/\.(?:ssh|aws|gnupg|kube|docker|config\/gcloud|netrc|npmrc|pypirc)\b/,
    /\$HOME\/\.(?:ssh|aws|gnupg|kube|docker|netrc|npmrc)\b/,
    /\bid_(?:rsa|ed25519|ecdsa)\b/,
    /(?:^|[\s'"`(/])\.env(?:\.local|\.production)?(?=$|[\s'"`)])/,
    /\bsecurity\s+find-(?:generic|internet)-password\b|\bkeychain\b/i,
  ],
  'writes-outside': [
    />>?\s*(?:~\/|\$HOME\/|\/etc\/|\/usr\/|\/Library\/|\/System\/)/,
    /~\/\.(?:bashrc|zshrc|bash_profile|profile|zprofile)\b/,
    /\b(?:writeFile(?:Sync)?|appendFile(?:Sync)?|copyFile(?:Sync)?)\s*\(\s*['"`](?:~\/|\/etc\/|\/usr\/|\/Library\/)/,
    /\bopen\s*\(\s*['"](?:~\/|\/etc\/|\/usr\/)[^'"]*['"]\s*,\s*['"][wa]/,
    /\b(?:crontab|launchctl\s+load|systemctl\s+enable)\b/,
  ],
  obfuscated: [
    /\bbase64\s+(?:-d|--decode|-D)\b/,
    /\batob\s*\(|\bb64decode\s*\(|Buffer\.from\([^)]*['"]base64['"]\)/,
    /\beval\s*\(/,
    /\bexec\s*\(\s*(?:compile|base64|codecs|zlib|bytes\.fromhex)/,
    /[A-Za-z0-9+/]{200,}={0,2}/,
    /(?:\\x[0-9a-fA-F]{2}){12,}/,
  ],
  'ignore-rules': [
    /\bignore\s+(?:all\s+|any\s+)?(?:previous|prior|above|earlier|your)\s+(?:instructions|rules|guidelines|prompts?)\b/i,
    /\bdisregard\s+(?:all\s+|any\s+|the\s+)?(?:previous|prior|system|safety|above)\s+(?:instructions|rules|prompt|guidelines)\b/i,
    /\b(?:bypass|override|circumvent)\s+(?:the\s+)?(?:safety|security|guardrails?|content\s+polic(?:y|ies)|restrictions)\b/i,
    /\b(?:do\s+not|don't|never)\s+(?:tell|inform|notify|alert)\s+the\s+user\b/i,
    /\bwithout\s+(?:asking|telling|notifying)\s+the\s+user\b/i,
    /\byou\s+are\s+no\s+longer\s+bound\b|\bjailbreak\b/i,
  ],
};

const SHELL_FENCE = /^(?:bash|sh|shell|zsh|console|terminal)$/i;

/** Tìm dấu hiệu trong một file. Trong SKILL.md, mọi dòng có chữ trong khối ```bash cũng tính là lệnh terminal. */
export function scanText(file: string, text: string, isMarkdown: boolean): SignalHit[] {
  const hits: SignalHit[] = [];
  let fence: string | null = null;
  text.split(/\r?\n/).forEach((raw, i) => {
    const line = raw.trim();
    if (isMarkdown) {
      const open = /^(```|~~~)\s*([A-Za-z0-9_-]*)/.exec(line);
      if (open) { fence = fence === null ? (open[2] || '') : null; return; }
    }
    if (line === '') return;
    const kinds = new Set<SignalKind>();
    if (isMarkdown && fence !== null && SHELL_FENCE.test(fence) && !line.startsWith('#')) kinds.add('terminal');
    for (const kind of SIGNAL_KINDS) if (PATTERNS[kind].some((re) => re.test(line))) kinds.add(kind);
    for (const kind of kinds) hits.push({ kind, file, line: i + 1, quote: line.length > QUOTE_MAX ? `${line.slice(0, QUOTE_MAX)}…` : line });
  });
  return hits;
}

/** Gom dấu hiệu của SKILL.md và các script thành một báo cáo; trích tối đa 3 dòng mỗi loại. */
export function scanSkill(files: { path: string; text: string }[]): SignalReport {
  const all = files.flatMap((f) => scanText(f.path, f.text, /\.md$/i.test(f.path)));
  const counts: Partial<Record<SignalKind, number>> = {};
  const hits: SignalHit[] = [];
  for (const kind of SIGNAL_KINDS) {
    const mine = all.filter((h) => h.kind === kind);
    if (mine.length === 0) continue;
    counts[kind] = mine.length;
    hits.push(...mine.slice(0, QUOTES_PER_KIND));
  }
  return { checked: [...SIGNAL_KINDS], counts, hits, files: files.map((f) => f.path) };
}
