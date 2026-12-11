# Coding Plan — F-17 Đa tiền tệ + giọng nói theo ngôn ngữ (DỰ THẢO, chờ duyệt spec)

Chỉ bắt đầu sau khi spec (`spec.md`) được duyệt và các câu hỏi Q1–Q6 có trả lời. Mỗi task nhỏ, kiểm được độc lập.

| # | Task | File chính | Xong khi (AC) | Test | Phụ thuộc | Trạng thái |
|---|---|---|---|---|---|---|
| T1 | Bảng cấu hình tiền tệ (mã, ký hiệu, trần, ngôn ngữ→tiền mặc định) + `Money.format/compact/parse` nhận `currency` | `mobile/lib/configs/currency_config.dart` (mới), `utils/money.dart` | AC2, AC4 | unit test từng tiền / locale | – | ☑ (code+test) |
| T2 | Migration + model: `events.currency`, `invitations.currency` (sqlite v+1, backend migration, DTO, entity, sync) | `services/storage/schema.dart`, models, `backend/src/database`, `events.*`, `invitations.*` | AC8, AC9 | test migration sqlite + e2e backend | T1 | ☑ (code+test) |
| T3 | Tiền tệ mặc định: Cài đặt + form sự kiện chọn tiền (khoá khi đã có dữ liệu) | `settings_tab`, `event_edit_screen`, controller | AC1 | widget test | T1, T2 | ☑ (code+test) |
| T4 | Thay mọi chỗ hiển thị/nhập tiền dùng tiền của sự kiện (danh sách, thẻ, thống kê, kế hoạch, lịch đi mừng, review sheet, quick entry) + trần theo tiền | ~30 file có `Money.` / `amount_vnd` | AC2, AC4 | test + grep | T1–T3 | ☑ (code+test) |
| T5 | Tổng xuyên sự kiện nhóm theo tiền (tab Sự kiện, báo cáo tuần) | `events_tab`, `surface_updater`, `notification_service` | AC3 | unit test | T4 | ☑ (code+test) |
| T6 | Widget Android + thông báo + Excel theo tiền sự kiện (+ cột mã tiền) | `surface_updater`, `export_service`, Kotlin widget | AC2 | test export + kiểm tay widget | T4 | ☑ (code+test) |
| T7 | Backend: `AmountParser` tách theo ngôn ngữ (đợt 1: vi, en, ko, ja, zh, id), luật số trần theo tiền, `currency_mismatch`, `locale`/`currency` trong `parse-gift` và `voice/segments`, prompt LLM theo ngôn ngữ | `backend/src/modules/ai/*`, `ai-parse/*`, `voice/*` | AC5, AC6, AC7, AC8 | unit test mỗi ngôn ngữ ≥ 10 câu + e2e | T2 | ☑ (code+test) |
| T8 | App: STT theo ngôn ngữ app (chọn locale nhận dạng của máy), gửi `locale` + `currency`, hiển thị cảnh báo `currency_mismatch` | `recording_controller`, `speech_logic`, chuỗi 16 locale | AC5, AC7 | unit test chọn locale + test controller | T7 | ☑ (code+test) |
| T9 | Chuỗi mới (16 locale) + `check_strings`, cập nhật tài liệu (01, 04, 05) | `xml_strings/*`, `docs/ai-workflow/input/*` | – | `py tool/check_strings.py` | T3–T8 | ☑ (code+test) |
| T11 | F-17b: dịch vụ tỷ giá (API + cache 12h + bảng tĩnh), quy đổi trong `AiService.processText`, đọc số theo tiền người nói, `data.fx`; app: `FxNote`, cảnh báo `fx:`, màn duyệt hiện quy đổi + "Giữ nguyên số gốc", chuỗi 16 locale | `ai/fx.service.ts`, `ai.service.ts`, `parse.service.ts`, `voice.service.ts`, `parsed_gift.dart`, `recording_controller`, `review_sheet` | AC10–AC12 | `fx.spec.ts`, `parsed_gift_test.dart` | T7, T8 | ☑ (code+test) |
| T10 | (Đợt 2) Bộ đọc/ prompt cho fr, de, es, pt, it, ru, tr, ar, fa | backend `ai/*` | AC5 (đợt 2) | unit test | T7 | ☐ |

## Thứ tự thực hiện
T1 → T2 → T3 → T4 → T5 → T6 (app) song song T7 → T8 (voice) → T9 → T10 (đợt 2).
Khuyến nghị tách 2 PR/bản build: **A = T1–T6 + T9 (tiền tệ)**, **B = T7–T8 (giọng nói)**, rồi **C = T10**.

## Kế hoạch lùi (rollback)
- Cột mới có mặc định `VND` nên app/backend cũ vẫn chạy; lùi bản = bỏ qua cột mới (không xoá dữ liệu).
- Backend nhận `locale`/`currency` tuỳ chọn; client cũ không gửi → hành vi tiếng Việt/VND như hiện tại.
- Deploy backend trước, app sau; có backup VPS như đợt trước.
