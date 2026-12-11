# Coding Plan — Quảng cáo AdMob + gói Basic/Pro + IAP thật

| # | Task | File | Xong khi (AC) | Test | Phụ thuộc | Trạng thái |
|---|---|---|---|---|---|---|
| T1 | Nền ads dùng chung trong `dsp_base` | `dsp_global_banner.dart`, `dsp_native_ad_card.dart`, `dsp_fullscreen_native_screen.dart`, `dsp_action_interstitial.dart`, `ads_config.dart` | F-16, BR-45 | analyze package | – | ✅ (nhánh `feat/global-ads-flows`, chưa merge main) |
| T2 | Nối ads vào GiftFlow (banner, splash, native ngôn ngữ, FSN, sau thao tác) | `app_ads.dart`, `ads_config.dart`, `main.dart`, màn ngôn ngữ/onboarding/Premium, Android (factory, manifest, gradle) | BR-45 | build dev + kiểm tay id test | T1 | ✅ (1.1.46-dev) |
| T3 | Màn IAP 2 gói Basic/Pro + mô tả quyền lợi | `premium_screen.dart`, `xml_strings/*` | F-15, BR-47 | `ui_screens_test.dart`, `check_strings.py` | – | ✅ |
| T4 | `AppAds.isPremium` chỉ true khi Pro | `app_ads.dart`, `premium_screen.dart` | BR-47 | kiểm tay | T3 | ✅ |
| T5 | Sheet đánh giá: 2 nút dài, căn giữa | `rate_app_dialog.dart` | yêu cầu UI | `rate_sheet_test.dart` | – | ✅ |
| T6 | Chốt số liệu hạn mức (ảnh/voice AI, giá năm, dùng thử) | `05` BR-47 | chủ sản phẩm điền | – | – | ☐ chờ quyết định |
| T7 | Backend: quyền gói theo tài khoản + quota theo gói (60/300 phong bì, ảnh/voice AI) | `backend/src/**` | BR-47 | `npm run build && npm test` | T6 | ☐ |
| T8 | Mobile: chặn thêm phong bì vượt hạn mức, hiển thị lượt AI còn lại, gợi ý nâng cấp | controllers, `envelope_ai_service.dart` | BR-47 | unit test | T7 | ☐ |
| T9 | IAP thật: `in_app_purchase`, xác minh Google Play API, khôi phục giao dịch, hết hạn/huỷ/hoàn tiền | mobile + backend | BR-46 | test + license tester | Play Console, T7 | ☐ |
| T10 | Merge nhánh `dsp_base` vào `main`, cập nhật `ref` ở GiftFlow/muvik | repo `dsp_base_app` | – | build | T2 | ☐ chờ duyệt |

## Thứ tự thực hiện
T1 → T2 ; T3 → T4 → T5 (xong) ; T6 → T7 → T8 → T9 ; T10 sau khi test ads ổn định.

## Kế hoạch lùi (rollback)
`git revert` commit mobile; ghim `dsp_base` về `2692ce3`. Pref `iap_demo_plan` đổi giá trị (`basic`/`pro`), giá trị cũ bị bỏ qua nên không cần migrate.
