# skillrank-collector

Bộ gom dữ liệu cho app SkillRank. Bước A2: phần đọc từng nguồn. Chạy trên Vercel (Vu chốt 21/12/2026, bỏ X).

- `src/sources/`: mỗi nguồn một hàm `read…(fetcher, …) → SourceResult`. Nguồn lỗi trả `error`, không làm hỏng bảng.
- `src/collect.ts`: `collectAll()` gọi 10 nguồn cùng lúc, trả danh sách nguồn thiếu.
- `src/sources/aiuxplayground.ts` (thêm 25/12/2026, Vu đề nghị): đọc sitemap của aiuxplayground.com, mỗi trang skill lấy link "View source" GitHub (kho + thư mục skill) và nhóm trong thẻ title. Chỉ tải lại trang có `lastmod` mới (lưu ở Blob `cache/aiuxplayground.json`), 3 trang một lúc. Không dùng con số không nhãn trên trang. Ghép theo tên như danh sách awesome; nhóm của trang thành ngành khi từ khóa không gắn được ngành.
- Kiểm thử: `npm test` (Node 22.18 trở lên, không cần cài thêm gói). Dữ liệu mẫu trong `test/fixtures/`.

Đã thử thật: GitHub (21/12/2026, 68 kho). Chưa thử thật vì máy dựng bị chặn mạng tới các trang đó: skills.sh (cần mã Vercel OIDC), SkillsMP, Claude Skills Hub, Claude Marketplaces, Hacker News, Stack Overflow, raw.githubusercontent cho các danh sách. Hình dạng dữ liệu của skills.sh, SkillsMP và Claude Skills Hub dựng theo tài liệu của họ; kiểm lại ngay lần chạy đầu trên Vercel.

Biến môi trường dự kiến: `GITHUB_TOKEN`, `STACKEXCHANGE_KEY` (tùy chọn), `SKILLSMP_KEY` (tùy chọn). Mã Vercel OIDC có sẵn khi chạy trên Vercel.

## Bước A3 · gộp trùng, chấm điểm, gắn ngành (21/12/2026)

- `src/merge.ts`: gộp cùng một skill ở nhiều nguồn thành một dòng. Khóa là kho GitHub + tên skill (`owner/repo#ten-skill`). Kho chứa nhiều skill (như anthropics/skills) thì mỗi skill một dòng. Skill không có kho thì ghép theo tên khi chỉ có đúng một skill trùng tên.
- `src/score.ts`: điểm = log(1 + mức tăng 24 giờ) + 0,5 × log(1 + điểm thảo luận) + số ngày có PR trong 7 ngày / 7 + 0,25 cho mỗi nguồn thêm. Mức tăng 24 giờ = lượt cài hôm nay trừ bảng hôm qua (cộng sao mới nếu kho chỉ có một skill). Ngày đầu chưa có bảng hôm qua thì dùng mức đổi theo giờ của skills.sh. Các hệ số là mặc định ban đầu, chỉnh sau 30 ngày có số thật.
- `src/fields.ts`: gắn Design, Engineering, Product, Data, Writing theo từ khóa trong tên và mô tả. Skill không khớp ngành nào chỉ hiện ở All.
- `src/sources/prs.ts`: đếm PR 7 ngày qua, chỉ hỏi cho 30 skill đầu (GitHub giới hạn 30 lượt tìm mỗi phút).
- `src/board.ts`: `buildBoard()` chạy cả chuỗi và trả bảng của ngày (giờ Việt Nam), 50 skill đầu, kèm danh sách nguồn thiếu. Skill chỉ có tên trong danh sách, không có số nào, không lên bảng.
- `scripts/try-board.ts`: chạy thử một lần và in 10 skill đầu.

Sửa ở bước này: đọc lại tài liệu skills.sh thì `installsYesterday` và `change` là số theo giờ, không phải theo ngày, nên bộ đọc skills.sh nay lấy tổng lượt cài và bỏ các bản sao (`isDuplicate`).

Chạy thử thật 21/12 (máy dựng chỉ đọc được GitHub và các danh sách awesome): ra 50 skill, 4 skill Design trong 50 đầu. Vì là ngày đầu và thiếu skills.sh nên bảng xếp theo số ngày có PR, rồi theo sao, chưa phải "đang lên" thật.

## Bước A4 · lưu bảng mỗi ngày (21/12/2026)

- `src/daily.ts` `runDaily()`: tìm bảng gần nhất trước hôm nay (tối đa 7 ngày), dựng bảng mới, gắn `rankChange` (dương là lên) và `isNew`, lưu, đưa lên làm `latest`, xóa ngày cũ hơn 30 ngày.
- Số của nguồn lỗi hôm nay được mang sang từ ngày trước, kèm ngày của số (`installsAt`, `starsAt`), nên mức tăng vẫn chia đúng theo số ngày.
- Không đọc được cả skills.sh lẫn GitHub, hoặc bảng rỗng: không lưu, không thay `latest`. App vẫn thấy bảng gần nhất.
- Kho chỉ có một skill có thêm khóa phụ `owner/repo#*`, để giữ hạng khi tên skill đổi giữa các ngày.
- `src/store.ts`: `memoryStore()` cho bài kiểm tra, `fileStore(dir)` cho chạy trên máy.

## Bước A5 · chạy trên Vercel (21/12/2026)

- `api/daily.ts`: hàm riêng chỉ lịch của Vercel gọi được (`@vercel/schedules`), lấy mã skills.sh bằng `@vercel/oidc`, lưu vào Vercel Blob (`src/blob-store.ts`): `days/<ngày>.json` và `latest.json` (công khai, lưu tạm tối đa 5 phút).
- `vercel.json`: lịch `skillrank-daily`, `0 7 * * *`, giờ `Asia/Ho_Chi_Minh`. Gói Hobby chạy lệch tối đa 15 phút (7:00 tới 7:15), vẫn trước thông báo 8:00. Lần chạy lỗi không tự chạy lại.
- Biến môi trường: `BLOB_READ_WRITE_TOKEN` (Vercel tự thêm khi nối kho Blob), `GITHUB_TOKEN` (nên có, để hỏi PR cho 20 skill thay vì 5), `STACKEXCHANGE_KEY` và `SKILLSMP_KEY` (không bắt buộc).
- Kiểm tra kiểu: `npm run typecheck` (cần `npm install`).

Còn phải kiểm khi đưa lên lần đầu: Vercel có dựng được file `.ts` nhập nhau bằng đuôi `.ts` không, skills.sh có nhận mã OIDC của dự án không, hình dạng JSON thật của skills.sh, SkillsMP, Claude Skills Hub.

Soát lại cuối phần A (21/12): 1 lỗi nặng, 7 lỗi vừa, đã sửa hết, mỗi lỗi có bài kiểm tra trong `test/review-fixes.test.ts`. 52/52 bài kiểm đạt.
