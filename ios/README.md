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

## iCloud sync (needs an Apple Developer account)

Saved skills, chosen fields, the daily board time and dismissed tips sync through iCloud's
key-value store. The code always keeps the copy in UserDefaults, so the app works the same
without iCloud. To turn syncing on: in Xcode, set the team under Signing & Capabilities, add the
iCloud capability with "Key-value storage", or set `CODE_SIGN_ENTITLEMENTS = SkillRank.entitlements`
(the file is in this folder, outside the synced app folder so it isn't copied into the app).

## Privacy manifest

`SkillRank/Resources/PrivacyInfo.xcprivacy`: no tracking, no collected data, UserDefaults with
reason CA92.1 (the app's own settings). The app no longer reads file dates, so no file-timestamp reason.

## Third-party icons

Icons named `hi-*` in `SkillRank/Assets.xcassets/Icons` come from Hugeicons free icons (MIT License, https://hugeicons.com, npm `@hugeicons/core-free-icons`), exported from the SkillRank Figma file.
