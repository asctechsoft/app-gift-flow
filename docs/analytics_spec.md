# Analytics spec (GiftFlow AI)

Cùng thiết kế cổng với Muvik: mọi event đi qua `Analytics` (`mobile/lib/utils/analytics.dart`) — kiểm tra tên,
tham số chỉ là chuỗi, im lặng khi Firebase chưa sẵn sàng (app chạy offline vẫn đủ). `RouteAnalytics.onRouting`
(`lib/utils/route_analytics.dart`) tự gửi `screen_view` cho mọi route có tên (bỏ qua dialog/bottom sheet).
GA4 không đổi tên được event: chốt tên ở đây trước khi phát hành.

## Quy tắc
- Tên event 1-40 ký tự, bắt đầu bằng chữ, chỉ chữ/số/gạch dưới, không tiền tố `firebase_`, `google_`, `ga_`.
- Tham số là chuỗi. Số lượng đổi thành dải ổn định (`countBucket`: `0`, `1-10`, `11-50`, `51-200`, `201-1000`, `1000+`).
- Không gửi dữ liệu cá nhân: không tên người, số tiền, ghi chú, email, đường dẫn file.
- Event mới: thêm helper trong `Analytics` + một dòng ở bảng dưới. Nút chưa có event riêng dùng `button_tap(screen, target)`.
- Test: `mobile/test/analytics_test.dart` (tên hợp lệ, mọi helper, bucket, không có Firebase vẫn chạy).

## Event
| Event | Tham số | Gửi từ | Trạng thái |
|---|---|---|---|
| `screen_view` | `screen_name` | RouteAnalytics | live |
| `splash_view` / `splash_end` | `destination` | Splash | live |
| `language_select` | `language`, `source` (first_run/settings) | LanguageController | live |
| `onboarding_view` / `onboarding_next_tap` | `step` | Onboarding | live |
| `onboarding_complete` | - | Onboarding | live |
| `login_view` / `login_tap` | `source` | Login, Settings, Profile | live |
| `login_result` | `result`, `source` | Login/Profile | live |
| `login_skip`, `logout` | - | Login, Settings | live |
| `nav_{home,events,list,me}_tap`, `main_tab_view` (`tab`) | - | Shell | live |
| `mic_fab_tap` | - | nút mic giữa | live |
| `button_tap` | `screen`, `target` | các nút chưa có event riêng (home, events, event_detail, gifts, add_menu, plan, invitations, export, scan, recording, record_result, event_edit, review_sheet, notif, google_sync…) | live |
| `event_create` | `type` | EventController.save | live |
| `event_edit` / `event_delete` / `event_switch` / `event_budget_set` / `event_expected_set` | - | EventController | live |
| `event_close` | `closed` | EventController | live |
| `event_detail_tab` | `tab` | EventDetail | live |
| `gift_add` | `method` (voice/manual/quick/scan) | Recording, GiftEdit, QuickEntry, Scan | live |
| `gift_edit`, `gift_undo_delete` | - | GiftController | live |
| `gift_delete`, `gift_confirm` | `bulk` | GiftController | live |
| `gift_search`, `gift_filter_apply`, `gift_filter_reset` | - | Gifts tab | live |
| `gift_sort_select` | `sort` | Gifts tab | live |
| `gift_select_mode` | `count_bucket` | Gifts tab | live |
| `gift_view` | `source` (list/detail) | openGift | live |
| `record_start` / `record_retry` / `record_open_settings` | - | RecordingController | live |
| `record_result` | `result`, `items_bucket` | RecordingController | live |
| `scan_start` | `source` (camera/gallery) | Scan | live |
| `scan_result` | `result` | EnvelopeScanController | live |
| `scan_confirm` | - | EnvelopeConfirm | live |
| `plan_tab_view` | `tab` | Plan | live |
| `plan_item_save`, `plan_guest_save` | `is_new` | Plan | live |
| `plan_item_delete`, `plan_budget_set`, `plan_template_apply`, `plan_guest_delete` | - | PlanController | live |
| `plan_guests_bulk_add` | `count_bucket` | PlanController | live |
| `plan_guest_status` | `status` | PlanController | live |
| `plan_menu_tap` | `action` | Plan | live |
| `invite_save` | `is_new` | InvitationController | live |
| `invite_delete` | - | InvitationController | live |
| `invite_status` | `status` | InvitationController | live |
| `invite_filter` | `filter` | Invitations | live |
| `statistics_tab` | `tab` | Statistics | live |
| `export_build` | `format` | Export | live |
| `export_share` | - | Export | live |
| `premium_view` | `source` (onboarding/settings_banner/quota) | Premium | live |
| `premium_close`, `purchase_restore_tap`, `manage_subscription_tap` | - | Premium / Billing | live |
| `premium_plan_select`, `purchase_start` | `plan` | Premium | live |
| `purchase_result` | `plan`, `result` | Billing | live |
| `quota_reached` | `kind` (envelope/ai_voice/ai_photo) | Quota, Plan, Scan | live |
| `settings_theme_select` | `theme` | Settings | live |
| `settings_toggle` | `setting`, `enabled` | SettingsController | live |
| `settings_select` | `setting`, `value` | SettingsController | live |
| `settings_row_tap` | `row` | Settings | live |
| `backup_sync_tap`, `backup_restore_tap` | - | Backup, SyncService | live |
| `widget_pin` | `kind` | Widgets | live |
| `legal_open` | `doc` | Settings | live |
| `settings_rate_submit` | `stars`, `store_opened` | RateAppDialog | live |
| `rate_dismiss` | - | RateAppDialog | live |
| `feedback_submit` | `mail_app_opened` | FeedbackService | live |
| `tour_step_view` / `tour_action` | `tab`, `step`, `action` | Tour | live |

## User property
`user_language`, `user_theme`, `user_plan` (free/basic/pro), `user_signed_in`, `user_event_count` (bucket).

## Lưu ý đã biết
- `plan_budget_set` và `event_budget_set` có thể bắn cùng lúc khi đặt ngân sách từ Kế hoạch.
- `settings_toggle(status_notification)` cũng bắn khi quyền thông báo bị từ chối (app tự tắt).
- Chưa gắn: ô nhập liệu, nút Back/đóng sheet, nút trong confirm dialog, đóng hộp đánh giá bằng chạm ngoài.
- Việc event thật đến GA4/DebugView cần xác nhận trên máy thật (host test chỉ kiểm tra tên/tham số).
