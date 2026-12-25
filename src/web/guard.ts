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

// Máy tìm kiếm và trình xem trước link (Slack, Facebook, X, LinkedIn…) luôn được vào, kể cả khi UA của họ có tên thư viện.
const SEARCH_AND_PREVIEW = [
  'googlebot', 'google-inspectiontool', 'bingbot', 'duckduckbot', 'yandexbot', 'baiduspider', 'applebot/',
  'facebookexternalhit', 'twitterbot', 'linkedinbot', 'slackbot', 'discordbot', 'telegrambot', 'whatsapp',
];
const AI_TOKENS = ['gptbot', 'chatgpt-user', 'oai-searchbot', 'claudebot', 'perplexitybot', 'bytespider', 'meta-externalagent'];

export function isBlockedAgent(userAgent: string): boolean {
  const ua = userAgent.trim().toLowerCase();
  if (ua.length === 0) return true;
  if (SEARCH_AND_PREVIEW.some((n) => ua.includes(n)) && !AI_TOKENS.some((n) => ua.includes(n))) return false;
  return BLOCKED.some((needle) => ua.includes(needle));
}
