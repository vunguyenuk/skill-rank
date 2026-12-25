export type SourceId =
  | 'skills.sh' | 'github' | 'awesome-list' | 'anthropic' | 'hackernews'
  | 'stackoverflow' | 'skillsmp' | 'claude-skills-hub' | 'claude-marketplaces' | 'aiuxplayground';

import type { Field } from './fields.ts';

export interface Metrics {
  /** Tổng lượt cài (skills.sh, bảng All Time). Mức tăng 24 giờ = tổng hôm nay trừ tổng trong bảng hôm qua. */
  installs?: number;
  /** Lượt cài trong giờ vừa qua (skills.sh, bảng Hot). Chỉ để soi dấu hiệu bơm số, không dùng tính điểm. */
  installsHour?: number;
  /** Lượt cài giờ vừa qua trừ cùng giờ hôm qua (skills.sh, bảng Hot). Chỉ lưu lại, không dùng tính điểm. */
  installsHourChange?: number;
  stars?: number;
}

/** Một skill như một nguồn thấy nó. Gộp trùng ở bước A3. */
export interface RawSkill {
  source: SourceId;
  name: string;
  /** "owner/repo", chữ thường, nếu tìm ra kho GitHub. Là khóa để gộp trùng. */
  repo?: string;
  url: string;
  description?: string;
  /** Mã trên skills.sh "{source}/{slug}", để hỏi trang kiểm an toàn. */
  skillsShId?: string;
  /** skills.sh: lượt cài trong giờ bằng (hoặc hơn) tổng, tức hôm qua chưa có lượt nào. */
  burst?: boolean;
  /** skills.sh: từ 3 skill trở lên trong cùng kho có đúng cùng một tổng lượt cài. */
  cluster?: boolean;
  /** skills.sh: nguồn là một tên miền web (ví dụ trang surge.sh), không phải kho GitHub. */
  webSource?: boolean;
  /** Ngành do chính nguồn ghi (AI UX Playground: nhóm của trang). Chỉ dùng khi tên và mô tả không gắn được ngành nào. */
  fields?: Field[];
  metrics: Metrics;
}

/** Một bài thảo luận (HN, Stack Overflow) nhắc tới skill. */
export interface Mention {
  source: SourceId;
  url: string;
  title: string;
  points: number;
  comments: number;
  repos: string[];
  createdAt: string;
}

export interface SourceResult {
  source: SourceId;
  skills: RawSkill[];
  mentions: Mention[];
  /** Có khi nguồn lỗi; bảng vẫn chạy tiếp với nguồn khác. */
  error?: string;
}

export type Fetcher = (url: string, init?: RequestInit) => Promise<Response>;
