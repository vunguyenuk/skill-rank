// Bước A3 · gắn ngành theo từ khóa trong tên và mô tả skill, để lọc "For you".
// So từng từ nguyên vẹn (ví dụ "ui" không bắt chữ "guide"). Một skill có thể có nhiều ngành, hoặc không có ngành nào (chỉ hiện ở All).
export const FIELDS = ['Design', 'Engineering', 'Product', 'Data', 'Writing'] as const;
export type Field = (typeof FIELDS)[number];

const WORDS: Record<Field, string[]> = {
  Design: ['figma', 'design', 'designer', 'ui', 'ux', 'hig', 'icon', 'icons', 'typography', 'font', 'fonts', 'color', 'colors', 'colour',
    'palette', 'layout', 'a11y', 'accessibility', 'contrast', 'wireframe', 'wireframes', 'prototype', 'prototypes', 'mockup', 'mockups',
    'illustration', 'brand', 'branding', 'animation', 'motion', 'sketch', 'canva', 'button', 'buttons', 'screen', 'screens'],
  Engineering: ['code', 'coding', 'git', 'github', 'commit', 'commits', 'diff', 'pr', 'test', 'tests', 'testing', 'debug', 'debugging',
    'bug', 'bugs', 'refactor', 'api', 'deploy', 'deployment', 'typescript', 'javascript', 'python', 'swift', 'swiftui', 'react', 'nextjs',
    'rust', 'backend', 'frontend', 'docker', 'kubernetes', 'ci', 'devops', 'terminal', 'cli', 'lint', 'mcp', 'security', 'database',
    'migration', 'compiler', 'sdk'],
  Product: ['product', 'prd', 'roadmap', 'roadmaps', 'spec', 'specs', 'requirements', 'requirement', 'okr', 'okrs', 'strategy',
    'research', 'interview', 'interviews', 'persona', 'personas', 'jira', 'linear', 'backlog', 'stakeholder', 'stakeholders', 'launch', 'pricing'],
  Data: ['data', 'sql', 'csv', 'excel', 'xlsx', 'spreadsheet', 'spreadsheets', 'sheets', 'analytics', 'chart', 'charts', 'dashboard',
    'dashboards', 'pandas', 'statistics', 'warehouse', 'bigquery', 'etl', 'ml', 'dataset', 'datasets', 'query', 'queries', 'notebook', 'jupyter'],
  Writing: ['write', 'writes', 'writing', 'writer', 'copy', 'copywriting', 'doc', 'docs', 'documentation', 'blog', 'email', 'emails',
    'content', 'grammar', 'translate', 'translation', 'proofread', 'rewrite', 'rewrites', 'draft', 'drafts', 'newsletter', 'story',
    'tone', 'readme', 'changelog'],
};

export function tagFields(name: string, description = ''): Field[] {
  const words = new Set(`${name} ${description}`.toLowerCase().split(/[^a-z0-9]+/).filter(Boolean));
  return FIELDS.filter((f) => WORDS[f].some((w) => words.has(w)));
}
