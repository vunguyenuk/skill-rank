// Chặn sớm các chương trình cào dữ liệu tự xưng tên trong User-Agent (thư viện tải trang, bot gom dữ liệu cho AI).
// Đây chỉ là lớp đầu: bot đổi tên giả làm trình duyệt thì lọt qua lớp này, nên trên Vercel còn bật thêm tường lửa
// (Bot Protection, AI Bots, giới hạn lượt gọi theo IP).
const BLOCKED = [
  // Thư viện và công cụ tải trang
  'curl', 'wget', 'python-requests', 'python-urllib', 'aiohttp', 'httpx', 'go-http-client', 'java/', 'okhttp',
  'node-fetch', 'axios', 'undici', 'libwww-perl', 'php/', 'ruby', 'scrapy', 'httpclient', 'colly', 'headlesschrome',
  'phantomjs', 'puppeteer', 'playwright', 'selenium',
  // Bot gom dữ liệu cho AI
  'gptbot', 'chatgpt-user', 'oai-searchbot', 'ccbot', 'claudebot', 'claude-web', 'anthropic-ai', 'google-extended',
  'perplexitybot', 'bytespider', 'amazonbot', 'applebot-extended', 'meta-externalagent', 'facebookbot', 'diffbot',
  'imagesiftbot', 'omgili', 'cohere-ai', 'youbot', 'timpibot', 'petalbot', 'ahrefsbot', 'semrushbot', 'mj12bot', 'dotbot',
];

export function isBlockedAgent(userAgent: string): boolean {
  const ua = userAgent.trim().toLowerCase();
  if (ua.length === 0) return true;
  return BLOCKED.some((needle) => ua.includes(needle));
}
