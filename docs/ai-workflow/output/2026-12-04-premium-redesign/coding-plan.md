# Coding Plan — Thiết kế lại màn Premium (GiftFlow Pro) với video nền

Phạm vi theo yêu cầu người dùng (chat 2026-12-04): UI theo mockup, video `bg_IAP.mp4` thay vùng ảnh con thỏ,
sóng che viền video, cỡ chữ gói tạm thời nhỏ + còn dòng ghi chú option từng gói, gói tháng trước gói năm.

| # | Task | File | Xong khi (AC) | Test | Trạng thái |
|---|---|---|---|---|---|
| T1 | Spec F-15 AC1-5, BR-41, blueprint 2.7 | `input/01`, `05`, `02` | spec cập nhật | – | ✅ |
| T2 | Asset: video `assets/videos/bg_iap.mp4`, poster WebP, dep `video_player`, `AppAssets.iapVideo/iapPoster` | `pubspec.yaml`, `pubspec.lock`, `app_assets.dart` | build lấy được asset | – | ✅ |
| T3 | `IapVideoHeader` (cover, lặp, mute, fallback poster) | `screens_iap/iap_video_header.dart` | F-15 AC1 | widget test (không có nền tảng video → poster) | ✅ |
| T4 | Dựng lại `PremiumScreen` (X, tiêu đề, 3 quyền lợi, 2 gói tháng→năm, Tiếp tục, khôi phục, điều khoản/riêng tư, sóng) | `premium_screen.dart`, `PrimaryButton.radius` | F-15 AC2-5 | `ui_screens_test.dart` | ✅ |
| T5 | Chuỗi mới/xoá chuỗi cũ ×16 locale | `xml_strings/*` | `check_strings.py` sạch | script | ✅ |
| T6 | Test, review, quality gate | tài liệu này | gate điền xong | – | ✅ |

Rollback: `git revert` commit; không đụng schema/API. Pref `iap_demo_plan` giữ nguyên tên.
