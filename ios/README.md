# SkillRank · app iPhone (SwiftUI)

Bước B1 (22/12/2026): khung app và màn Today, theo các màn SkillRank trong file Figma Teera.

- Cần Xcode 16 trở lên, iOS 18 trở lên.
- Mở `ios/SkillRank.xcodeproj`, chọn Team của bạn ở mục Signing, chọn máy ảo iPhone rồi bấm Run.
- Màn Today đọc `latest.json` mà bộ gom lưu lên Vercel Blob mỗi sáng. Mọi số lấy thẳng từ bảng đó; chỗ bảng chưa có số thì ghi "—" hoặc "No data yet".
- Có bảng lưu trong máy để xem khi mất mạng; kéo xuống để tải lại.

## Có gì

- `Design/`: màu (Dark/Light) theo bộ biến Teera, khoảng cách, bo góc, kiểu chữ Geist ghép với cỡ chữ động của iPhone.
- `Components/`: SRBadge, SRFilter, SourceLogo, SkillRow (có trạng thái chưa kiểm an toàn và chưa đủ số), SRBanner, EmptyState, ScreenHeader.
- `Screens/`: TodayView, SavedView (màn trống, lưu skill làm ở bước sau).
- `Resources/Fonts/`: Geist và Geist Mono (giấy phép SIL OFL 1.1, tệp OFL.txt).
- Logo nguồn: đường nét từ Simple Icons 13.21.0 (CC0).

## Chưa có ở B1

Trang chi tiết skill, lưu skill, chọn lĩnh vực lần đầu, Settings, thông báo 8:00. Lĩnh vực mặc định là Design và Engineering cho tới khi có màn chọn.
