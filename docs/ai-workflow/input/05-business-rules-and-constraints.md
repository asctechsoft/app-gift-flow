# 05 - Business Rules and Constraints (Gift Voice)

Nguồn: mã nguồn thực tế trong `mobile/` và `backend/` (đối chiếu tại thời điểm viết). Mã `BR-nn` là đánh số của tài liệu này, **không** trùng với `BR01..BR15` trong `GiftVoice_AI_Implementation_Blueprint_v1.docx` (blueprint) và các chú thích `BR06/BR07/BR12...` rải rác trong code; cột "Blueprint" ánh xạ khi có.
Quy ước đường dẫn: `M:` = `mobile/lib/`, `B:` = `backend/src/`, `T:` = test. Cột Test: **Có** = có test tự động kiểm đúng hành vi đó; **Một phần** = chỉ test một nhánh/gián tiếp; **Không** = không tìm thấy test.

Tóm tắt giá trị cấu hình mặc định (đọc từ `B:config/config.ts` và `M:configs/app_config.dart`):

| Tham số | Mặc định | Nơi định nghĩa |
|---|---|---|
| Trần số tiền / phong bì | 1.000.000.000 VND (`MAX_AMOUNT_VND`; client `AppConfig.maxAmountVnd`) | `B:config/config.ts:89`, `M:configs/app_config.dart:28` |
| Cửa sổ trùng | 10 phút (`DUPLICATE_WINDOW_MINUTES`; client `AppConfig.duplicateWindow`) | `config.ts:92`, `app_config.dart:40` |
| Quota AI / người dùng | 300 lượt / tháng (`QUOTA_LIMIT_PER_PERIOD`) | `config.ts:88` |
| Trần AI toàn hệ thống | 3000 lượt / ngày (`AI_GLOBAL_DAILY_LIMIT`, 0 = không giới hạn) | `config.ts:104` |
| Guest mới / IP | 20 / ngày (`NEW_GUESTS_PER_IP_PER_DAY`) | `config.ts:105` |
| Ảnh phong bì tối đa | 2.621.440 byte = 2,5 MB sau giải mã (`MAX_ENVELOPE_IMAGE_BYTES`) | `config.ts:85` |
| Audio (legacy) | 3 MB, 30 giây (`MAX_AUDIO_BYTES`, `MAX_AUDIO_SECONDS`) | `config.ts:90-91` |
| JWT access / refresh | 900 giây / 30 ngày | `config.ts:77-78` |
| Throttle toàn cục | 120 request / 60 giây | `config.ts:94-95` |
| Export TTL | 30 phút (`EXPORT_TTL_MINUTES`) | `config.ts:97` |
| `STORE_TRANSCRIPT` | true | `config.ts:93` |
| `APP_CHECK_MODE` | off | `config.ts:101` |

---

## A. Dữ liệu tiền mừng

### BR-01 - Mỗi bản ghi thuộc đúng một sự kiện và một chủ sở hữu; không đọc/sửa dữ liệu người khác
- Mọi query lọc `ownerId`; bản ghi/sự kiện không thuộc về -> **404** (chống dò id/IDOR): `B:modules/gifts/gifts.service.ts:62-66`, `B:modules/events/events.service.ts:39-43`; PUT upsert trên id của người khác -> 404 (`gifts.service.ts:174-175`, `events.service.ts:78-79`). `JwtAuthGuard` bắt buộc trên route dữ liệu (`B:modules/auth/jwt-auth.guard.ts`).
- Blueprint: BR01.
- Test: **Có** - `B:test/app.e2e-spec.ts:497` (IDOR gift/event/export), `:441` (plan), `sync.e2e-spec.ts:62` (lịch đi mừng).

### BR-02 - Số tiền là VND nguyên, dương, không vượt trần
- Server: `assertValid` từ chối `amount < 0 || amount > maxAmountVnd` -> 400 `amount_out_of_range` (`gifts.service.ts:52-55`). DTO có lớp chặn rộng hơn `HARD_MAX = 2.000.000.000` (`gifts.dto.ts:19, 26, 40, 48, 57`); `@IsInt()` buộc số nguyên. Trần thực thi là `MAX_AMOUNT_VND` (mặc định 1 tỷ), DTO chỉ là lưới an toàn.
- AI: số tiền lớn hơn trần bị đặt `null` + cảnh báo `amount_out_of_range` (`B:modules/ai/ai.service.ts:97-100`).
- Client: `AppConfig.maxAmountVnd = 1000000000` (`app_config.dart:28`); màn xác nhận phong bì báo `err_amount_max` khi vượt (`M:presentation/screen_scan/envelope_confirm_screen.dart:81`); `decideSave` không auto-save khi `a <= 0 || a > maxAmountVnd` (`M:models/data_models/parsed_gift.dart:65`); `Money.parse` trả `null` nếu hơn 12 chữ số (`M:utils/money.dart:36`).
- Blueprint: BR02 ("lớn hơn 0 và dưới trần").
- Test: **Một phần** - `ai.service.spec.ts:96` (AI chặn vượt trần), `mobile/test/parsed_gift_test.dart:82` (decideSave 0/âm/vượt trần). Không có test HTTP cho 400 `amount_out_of_range` của `assertValid`; không test `Money.parse` 12 chữ số.
- Lưu ý: ràng buộc "dưới trần" là `<=` trần (trần 1.000.000.000 được chấp nhận); backend cho phép `amount_vnd = 0` với trạng thái chưa xác nhận (xem BR-03/BR-06).

### BR-03 - Bản ghi `confirmed` phải có tên khách (không rỗng) và số tiền > 0
- `assertValid`: khi `status === 'confirmed'` -> `amount <= 0` => 400 `amount_invalid`; tên rỗng => 400 `name_required` (`gifts.service.ts:56-59`). Tạo tay dùng DTO `@Min(1)` (`gifts.dto.ts:40`).
- Bản ghi `pending_review` được phép `amount = 0` và/hoặc tên rỗng (để lưu "chỉ có tên" khi quét phong bì: `M:controller/gift_controller.dart:133-154`).
- Blueprint: BR02/BR05/BR14.
- Test: **Không** (chỉ các luồng hợp lệ trong `app.e2e-spec.ts:98`; không có case 400 `name_required/amount_invalid`).

### BR-04 - Tập trạng thái bản ghi
- Client: `processing`, `pending_review`, `confirmed`, `failed` (`M:models/ui_models/gift_status.dart:41-57`); "đã xoá" không phải trạng thái mà là `deletedAt` (xoá mềm).
- Wire/backend: chỉ `confirmed` và `pending_review` được nhận qua PUT/PATCH (`GIFT_STATUSES`, `gifts.dto.ts:15`); `processing` và `failed` **không bao giờ đồng bộ lên server** (`M:services/application/sync_service.dart:185-188`, `recording_controller.dart:532-536`). Nguồn: `voice|manual` (`gifts.dto.ts:16`); nhóm khách `mine|parents` (`:17`, `M:gift_status.dart:81-89`), giá trị lạ -> `mine` ở client, 400 ở server.
- Blueprint: BR04 (blueprint liệt kê `deleted` là trạng thái; code dùng `deletedAt`).
- Test: **Một phần** - `app.e2e-spec.ts:608` (nhóm khách, từ chối giá trị lạ), `mobile/test/utils_test.dart:28` (map round trip). Không có test việc không đẩy `processing/failed`.

### BR-05 - Chỉ bản ghi `confirmed` (chưa xoá) vào tổng chính; chờ duyệt tách riêng
- Server thống kê: `confirmed` cho tổng/đếm/khách; `pending_review` tách riêng (`B:modules/statistics/statistics.service.ts:16-45`). Export: tổng chỉ cộng `confirmed` (`B:modules/export/export.service.ts:42, 64`), `includePending` thêm cột trạng thái.
- Client: `EventStats` doc "SUM(amount) của confirmed, chưa xoá" (`M:repository/gift_repository.dart` các truy vấn `status = 'confirmed'` tại `:186, 243-270, 460, 479`; `pendingCount/pendingVnd` riêng).
- Blueprint: BR04, BR10.
- Test: **Có** - `app.e2e-spec.ts:98` (thống kê), `:553` (đối soát tổng export), `mobile/test/ui_screens_test.dart:247` (truy vấn danh sách/khách/xu hướng).

### BR-06 - Tên rỗng hoặc số tiền mơ hồ/thiếu/nghi trùng -> `pending_review`, không tự xác nhận
- Backend parse: `needsReview = candidate.needs_review || dups.length > 0 || !name || amount === null || amount <= 0` (`B:modules/ai-parse/parse.service.ts:102`); voice: `empty -> failed`, thiếu/nghi trùng -> `pending_review` (`voice.service.ts:109-113`).
- Client `decideSave` (`parsed_gift.dart:56-67`): chỉ `autoSave` khi bật `autoSave` trong cài đặt (mặc định **true**, `M:controller/settings_controller.dart:20`), `needsReview=false`, không trùng, tên không rỗng, `0 < amount <= trần`; mặc định thiếu `needs_review` = cần duyệt (`parsed_gift.dart:39`). Chưa xác nhận thì không cộng vào tổng (BR-05).
- Phong bì chỉ có tên -> `pending_review` amount 0 (`gift_controller.dart:133-154`).
- Blueprint: BR05, BR14 ("Khách chưa rõ" chỉ dưới pending - code để tên rỗng, không chèn chuỗi giả).
- Test: **Có** - `ai.service.spec.ts:66`, `mobile/test/parsed_gift_test.dart:51-90`, `app.e2e-spec.ts:153, 203-260`.

### BR-07 - Cảnh báo trùng: cùng sự kiện + cùng tên (không dấu) + cùng số tiền trong 10 phút
- Server `findDuplicates`: bỏ qua nếu tên rỗng/số tiền <= 0; điều kiện `ownerId, eventId, amountVnd, deletedAt IS NULL, createdAt >= now - window`, so tên bằng `fold` (bỏ dấu) (`gifts.service.ts:266-280`). Mọi trạng thái đều tính. Kết quả -> cảnh báo `possible_duplicate` + buộc `pending_review`; **không** tự gộp/xoá, người dùng quyết định (`voice.service.ts:105-113`, `parse.service.ts:99-102`).
- Client `findDuplicates`: cùng điều kiện nhưng chỉ xét `status IN ('confirmed','pending_review')` và `created_at >= now - AppConfig.duplicateWindow` (`gift_repository.dart:307-330`); hỏi xác nhận bằng hộp thoại khi lưu tay/phong bì (`envelope_confirm_screen.dart:90-99`), gắn warning `possible_duplicate` nếu người dùng vẫn giữ.
- Hai khách trùng tên hợp lệ vẫn lưu được (blueprint BR06).
- Test: **Một phần** - server `app.e2e-spec.ts:153-175, 247-258`. Không test biên cửa sổ 10 phút, không test phía client (`duplicatesOf`).
- Khác biệt cần biết: server dùng `createdAt` và mọi trạng thái; client chỉ confirmed/pending. Cửa sổ 10 phút server cấu hình được, client là hằng số (hai giá trị có thể lệch).

### BR-08 - Idempotency theo `request_id` / id bản ghi
- `parse-gift`: tìm job `(ownerId, requestId)`; đã có `responseJson` -> trả lại nguyên kết quả, **không gọi AI, không trừ quota**; đang `processing` chưa quá 60 giây -> 409 `processing`; job treo cũ hơn 60 giây -> xoá và chạy lại (`parse.service.ts:49-58`). Insert job lỗi (đồng thời) -> hoàn quota + 409 (`:79-83`).
- Voice: cùng cơ chế (`voice.service.ts:50-59, 82-86`); gift tạo từ voice dùng `id = request_id` (`:117`).
- Nhập tay: `client_request_id` là id bản ghi, gửi lại trả bản đã có (`gifts.service.ts:124-125`). Event: `create` với id đã tồn tại -> trả bản cũ, id của người khác -> 404 (`events.service.ts:50-55`). PUT upsert của gift/event/plan/invitation theo id.
- Client: `request_id = id bản ghi` (`M:controller/recording_controller.dart:440-450`); thử lại dùng **cùng id** (`retry`, `:545-556`).
- Blueprint: BR07.
- Test: **Có** - `app.e2e-spec.ts:98` (idempotent nhập tay), `:153`, `:236` (cùng kết quả, chỉ trừ 1 lượt).

### BR-09 - Sự kiện đã đóng không nhận bản ghi mới
- Server: 409 `event_closed` ở voice (`voice.service.ts:62`), parse-gift (`parse.service.ts:61`), tạo tay (`gifts.service.ts:122-123`). **Không** chặn ở `PUT /v1/gifts/:id` (`gifts.service.ts:172-215` chỉ gọi `getOwned(..., true)`), nên đồng bộ/khôi phục vẫn ghi được vào sự kiện đã đóng.
- Client: không mở mic/nhập nhanh khi `isClosed` (`recording_controller.dart:121-124`, `M:presentation/screen_shell/shell_screen.dart:83, 90, 129` + toast `event_closed_no_record`); sự kiện đóng không được lập nhắc (`notification_service.dart:478`).
- Test: **Không** (không tìm thấy test `event_closed`).

### BR-10 - Giai đoạn sự kiện (event phase) và loại/trạng thái sự kiện
- `EventPhase { ongoing, upcoming, ended }` **suy ra**, không lưu (`M:models/data_models/gift_event.dart:1, 43-55`): đã đóng -> `ended`; ngày sự kiện (yyyy-MM-dd) sau hôm nay -> `upcoming`; ngày không parse được -> `ongoing`; trong 7 ngày sau ngày diễn ra -> `ongoing` ("còn nhận phong bì tới 7 ngày sau lễ"); quá 7 ngày -> `ended`.
- Chỉ trạng thái `closed` (không phải phase `ended`) mới chặn ghi phong bì (BR-09). Phase dùng cho lọc/nhãn ở `events_tab.dart`, `home_tab.dart`, `event_detail_screen.dart`.
- Trạng thái lưu: `active|closed` (`B:modules/events/events.dto.ts:17`); loại: `wedding, engagement, birthday, housewarming, baby_month, other` (`events.dto.ts:16`; comment ở `gift_event.dart:26` liệt kê thiếu `birthday/baby_month`); `budget_vnd` 0..2.000.000.000 (`events.dto.ts` `@Max(2_000_000_000)`). Đóng/mở lại sự kiện bằng `EventController.setClosed` (`event_actions.dart:60-66`). Sự kiện luôn "đang chọn" duy nhất (`active`, ưu tiên sự kiện chưa đóng, `event_controller.dart:41`).
- Test: **Không** (không có test `phaseOn`).

### BR-11 - Không đổi sự kiện khi mic đang chạy
- `RecordingController.start` chốt `_event = active` tại thời điểm bắt đầu và mọi bản ghi của phiên dùng `_event` đó (`recording_controller.dart:120-124, 440-447`); màn ghi âm là route fullscreen không navbar (`M:values/app_pages.dart`, `fullscreenDialog: true`) nên không có đường đổi sự kiện giữa phiên.
- App xuống nền/có cuộc gọi -> tắt mic ngay, không ghi nền (`recording_controller.dart:112-117`).
- Blueprint: BR08, S11.
- Test: **Không**.

### BR-12 - Xoá mềm, hoàn tác, không xoá vĩnh viễn ngay
- Gift/Event: `deletedAt` + `updatedAt`, ghi audit, idempotent (`gifts.service.ts:255-263`, `events.service.ts:115-123`); client `softDelete`/`restore` trong transaction cùng outbox (`gift_repository.dart:95-122`); hoàn tác phong bì vừa thêm: `RecordingController.undoItem` -> `GiftController.delete` (`recording_controller.dart:577-580`), `undoDelete` (`gift_controller.dart:203-207`).
- Upsert "hồi sinh" bản ghi (`deletedAt = null`): `gifts.service.ts:208`, `events.service.ts:92`, plan/invitations tương tự.
- Blueprint: BR09, BR13. **Xoá vĩnh viễn theo yêu cầu dữ liệu: chưa có endpoint/job nào** (không tìm thấy trong `backend/src`).
- Test: **Một phần** - `app.e2e-spec.ts:98` (xoá mềm); không test undo ở client.

### BR-13 - Xung đột đồng bộ: last-write-wins theo `updated_at` do client gửi
- Nếu `incoming.updated_at < existing.updatedAt` -> trả bản server, không ghi đè: `gifts.service.ts:197`, `events.service.ts:82`, `plan.service.ts:103, 169`, `invitations.service.ts:80`. `updated_at` nhận từ client (`gifts.service.ts:177`) - dựa đồng hồ thiết bị.
- Test: **Có** - `app.e2e-spec.ts:135, 342`, `sync.e2e-spec.ts:62`.

### BR-14 - Quy tắc outbox/đồng bộ (client)
- Mỗi `(entity, id)` tối đa một dòng, ghi đè bằng `ConflictAlgorithm.replace` (`M:repository/outbox_repository.dart:25-42`); event đẩy trước, sau đó theo `id` tăng, lô 50, tối đa **6** lần thất bại/dòng (`:45-53`); "Đồng bộ ngay" gọi `resetAttempts` (`sync_service.dart:96`).
- Debounce 2 giây sau mỗi lần ghi (`:88-92`); khi mất mạng thử lại mỗi 30 giây (`:69-71`) và khi mạng quay lại (`:61-66`).
- Lỗi nghiệp vụ 4xx của một bản ghi chỉ `markFailed`, không chặn bản ghi khác (`:115-120`); DELETE 404 coi như xong (`:194-200`); bản ghi `processing/failed` không đẩy (`:185-188`); thành công mới `markSynced` theo đúng `updated_at` (`gift_repository.dart:markSynced`) nên sửa trong lúc đẩy không bị đánh dấu nhầm.
- Khôi phục không nhân đôi: upsert theo id, cursor phân trang (`sync_service.dart:204-237`).
- Test: **Không** ở mobile (chỉ `db_migration_test`); server có `sync.e2e-spec.ts` (đăng nhập Google, gộp, khôi phục thiết bị mới `:153`).

### BR-15 - Offline: nhập tay và xem cache được; AI cần mạng; không mất bản ghi
- Phong bì giọng nói lưu local trước ở trạng thái `processing` (`enqueue: false`, chưa tính tổng) (`recording_controller.dart:440-450`); offline/lỗi mạng -> `failed` + banner `err_offline/err_network`, giữ nguyên `transcript` để **thử lại** (`:467-482, 532-536, 545-556`).
- Quota hết (429/`quota_exceeded`) -> banner `err_quota`, bản ghi `failed` (`api_client.dart:24 isQuota`, `recording_controller.dart:483-490`).
- Blueprint: BR11.
- Test: **Không**.

---

## B. Giọng nói, AI và phân tích

### BR-16 - Quy tắc thu giọng nói trên máy (một lượt nói = một phong bì)
- Chọn locale tiếng Việt: ưu tiên `vi_VN`, rồi `vi*`; máy không hỗ trợ -> `null` (không tự đổi ngôn ngữ) (`M:services/application/speech_logic.dart:6-15`).
- `TurnBuffer`: partial chỉ hiển thị, không gửi; final lặp bị bỏ; chuỗi < `minLetters = 3` ký tự (bỏ khoảng trắng) không gửi; chống gửi trùng trong 5 giây (`:27-128`). `TurnPolicy.maxAutoTurns = 100` lượt tự nghe liên tiếp; lượt rỗng không tự nghe lại; chạm mic đặt lại bộ đếm (`:157-172`). Nhắc nói to/rõ sau 4 giây (`voiceHint`, `:143-152`).
- Cài đặt: tự cắt khi im lặng mặc định bật, `silenceMs` mặc định 5000 ms (`M:controller/settings_controller.dart:16-17`).
- Chỉ gửi văn bản (không gửi audio): `ApiClient.parseGift` (`api_client.dart:~283-295`).
- Test: **Có** - `mobile/test/speech_logic_test.dart` (toàn bộ nhóm).
- Lưu ý: các hằng `speechThresholdDb=-40`, `minSegmentMs=900`, `maxSegmentMs=20000` trong `app_config.dart:30-37` không còn được dùng (code chết từ pipeline audio cũ).

### BR-17 - Ràng buộc đầu vào `POST /v1/ai/parse-gift`
- `event_id` UUID, `request_id` UUID, `text` 2..500 ký tự (`B:modules/ai-parse/parse.dto.ts`); văn bản chuẩn hoá khoảng trắng, sau khi bỏ ký tự không phải chữ/số phải >= 2 (`parse.service.ts:46-47`, 400 `text_empty`); sự kiện phải của mình (404) và chưa đóng (409) (`:60-61`).
- Endpoint **chỉ phân tích, không tạo bản ghi quà** (`parse.service.ts` header; việc lưu do client qua PUT).
- Test: **Có** - `app.e2e-spec.ts:203-269` (không tạo bản ghi, idempotent, xác thực/quyền/đầu vào, 413 cho text quá lớn `:320`).

### BR-18 - Quy tắc đọc số tiền (bộ xác định ưu tiên hơn LLM)
- Bộ đọc số xác định `parseVnAmount` (`B:modules/ai/vn-amount.ts`): "hai triệu rưỡi"=2.500.000, "500k"/"500 ngàn"=500.000, "một triệu hai"=1.200.000 (`:123-128`); "rưỡi" nhân nửa đơn vị gần nhất (`:115-118`); **số trần 10..999 không đơn vị = nghìn đồng** ("500" -> 500.000đ, "20" -> 20.000đ) (`:131-133`); **số trần < 10 không đơn vị -> mơ hồ, không đoán** (`:134-136`); "một triệu hai mươi" -> mơ hồ (`:127`); "củ" = triệu, "cụ" (người lớn tuổi) không phải đơn vị (`:151-152`); "đô/đồ/đồng/đ/vnd" bị bỏ qua (`:40-41`); nhiều số tiền ("hai triệu à nhầm ba triệu") lấy **số cuối** và đánh dấu `multiple` (`:185-198`); hai từ chỉ chữ số liền nhau ở đầu cụm coi là tên ("Bác Tư năm trăm") (`:61-68`).
- `AiService.normalize` (`ai.service.ts:66-123`): luật xác định mơ hồ -> `amount = null` + `amount_ambiguous` (`:83-86`); LLM khác luật -> dùng luật, thêm `amount_mismatch`, buộc duyệt (`:90-93`); `multiple` -> `self_correction` (`:95`); vượt trần -> `amount_out_of_range` (`:97-100`); thiếu -> `amount_missing` (`:101-102`); LLM tự đánh `needs_review` không lý do chỉ được bỏ qua khi số tiền khớp bộ đọc số **và** tên xuất hiện nguyên văn trong câu nói, nếu không thêm `model_unsure` (`:108-112`); transcript < 3 ký tự chữ/số -> `no_content` (`:46-58`). Tên > 200 ký tự cắt, quan hệ > 100 cắt (`:69-77`).
- Prompt LLM (`B:modules/ai/providers.ts:75-93`): giữ nguyên xưng hô ("Anh Long"), không bịa tên/số tiền, nhiều người/số tiền -> `multiple_entries`, `needs_review` chỉ true khi có cảnh báo; schema JSON `strict` (`:61-73`, `:117`); `temperature: 0` (`:110`).
- Test: **Có** - `B:modules/ai/vn-amount.spec.ts` (toàn bộ), `ai.service.spec.ts:18-133`.
- Cảnh báo tài liệu: comment ở `ai.service.ts:84` ("năm trăm" - không đoán đơn vị) và doc đầu `vn-amount.ts:142-145`/comment `:6` còn nói "năm trăm" là mơ hồ, **mâu thuẫn** với hành vi hiện tại (và với blueprint BR05); hành vi đúng là theo test (`vn-amount.spec.ts:46-59`, `ai.service.spec.ts:46-57`).

### BR-19 - Lỗi nhà cung cấp AI: hoàn lại lượt, không tính phí người dùng
- `parse-gift`: 502 `provider_error`, `quotas.release`, xoá job để thử lại cùng `request_id` (`parse.service.ts:88-93`); voice: job `failed` (`voice.service.ts:91-97`); phong bì: `release` rồi 502 (`B:modules/ai-parse/envelope.service.ts:41-45`). Provider có timeout (`AI_TIMEOUT_MS=25000`) và retry giới hạn (`AI_MAX_RETRIES=1`, chỉ lỗi mạng/429/5xx; `providers.ts:6-31`); không log body/Authorization (`:20`).
- Test: **Có** - `ai.service.spec.ts:230` (phong bì), `security.e2e-spec.ts:115` (hoàn cả quota user lẫn trần toàn hệ thống).

### BR-20 - Quy tắc phong bì: AI chỉ đọc TÊN, không bao giờ đọc/trả số tiền
- Prompt vision: "Chỉ làm một việc: tìm TÊN NGƯỜI TẶNG", loại tên cô dâu/chú rể/người nhận, lời chúc, số điện thoại, địa chỉ, số tiền; **"KHÔNG ĐƯỢC bịa tên"**; `has_amount_text` chỉ là cờ boolean; **"KHÔNG trả về số tiền"** (`B:modules/ai/vision-provider.ts:5-13`).
- Kiểu kết quả không có trường số tiền (`EnvelopeResult`: `names`, `best_name`, `relationship_guess`, `has_amount_text`) (`B:modules/ai/envelope.ts:8-13`). `parseEnvelopeOutput` chịu JSON hỏng (trả rỗng, không ném lỗi), tối đa **3** tên, sắp theo confidence, bỏ trùng (`:52-87`). `cleanPersonName` loại chuỗi có chữ số, ký tự lạ, lời chúc (`mung/chuc/tran trong/...`), "null/unknown/không rõ", dài ngoài 2..60 (`:35-49`).
- Ảnh: base64 thuần (bỏ tiền tố `data:`), <= 2,5 MB sau giải mã -> 413 `image_too_large`; mime chỉ `image/jpeg|png`; body parser riêng 4 MB cho route này (`envelope.service.ts:27-35`, `envelope.ts:98-106`, `envelope.dto.ts`, `B:app.setup.ts:18`). **Không lưu ảnh**, log chỉ ghi kích thước/số tên, không ghi ảnh/tên (`envelope.service.ts:8-12, 47`). Tính vào **cùng quota** người dùng + trần toàn hệ thống (`:38`); throttle 20/phút (`parse.controller.ts:34`); App Check bắt buộc ở chế độ enforce (`:32`).
- Client: tiền không đọc từ ảnh, do người dùng nhập (`M:controller/envelope_scan_controller.dart:15-16`); ô tiền ở màn xác nhận để trống, chỉ hiện gợi ý `scan_amount_seen` khi `hasAmountText` (`envelope_confirm_screen.dart:34, 320-323`); dự phòng ML Kit chỉ đặt `hasAmountText`, **bỏ** số tiền (`envelope_scan_controller.dart:146-153`). Ảnh thu nhỏ <= 1280 px, JPEG q82 trước khi gửi (`M:services/application/envelope_ai_service.dart:93-101`). Chỉ tiếng Việt (`locale: 'vi'`, `envelope.dto.ts`).
- Lưu ý: `EnvelopeScanner.parse` (`M:services/application/envelope_scanner.dart:151-186`) vẫn có logic dò số tiền (>= 10.000 và <= 1 tỷ); hiện kết quả này không được điền vào form, nhưng đây là bề mặt dễ vi phạm quy tắc nếu ai đó nối `amountVnd` vào UI. Lời nhắn ghi tiền ở dự phòng OCR lấy tối đa 3 dòng chữ bất kỳ làm "tên" (confidence 0.3) mà không lọc lời chúc/số điện thoại (`envelope_scan_controller.dart:147`).
- Test: **Có** - backend `ai.service.spec.ts:135-240`, `app.e2e-spec.ts:271-322`; mobile `notif_logic_test.dart:28-47` (`EnvelopeAiResult` không có số tiền), `scanner_test.dart` (OCR). Không có test khẳng định "AI không bao giờ điền số tiền" ở tầng UI/controller (`EnvelopeConfirmScreen`, `_fallback`).

### BR-19b (ghi chú) - Pipeline STT/LLM
- `AI_PROVIDER=mock|openai`; mock chạy trọn luồng không cần khoá (`B:modules/ai/ai.module.ts`); `openai` yêu cầu `OPENAI_API_KEY`, `STT_MODEL`, `LLM_MODEL` (fail-fast, `config.ts:121-124`); model vision mặc định = `LLM_MODEL` (`config.ts:84`).

---

## C. Quota, chi phí và chống lạm dụng

### BR-21 - Quota AI theo người dùng và theo gói, tính theo NGÀY, kiểm soát hoàn toàn ở server
- Hạn mức theo gói (BR-47) tính **mỗi ngày**, kỳ = `D<yymmdd>` UTC (`quotas.service.ts` `dayPeriod`); ảnh quét (`photo`) và ghi giọng nói (`voice`) có bộ đếm riêng. Trừ **nguyên tử** `UPDATE ... SET used = used + 1 WHERE used < quota_limit`, hết -> 429 `quota_exceeded`. Voice gói Pro = `UNLIMITED` (-1): không đếm theo người dùng nhưng vẫn chịu trần toàn hệ thống (BR-22). Biến `QUOTA_LIMIT_PER_PERIOD` không còn dùng để chặn. `GET /v1/me` trả `limits {max_gifts, ai_photo{limit,used}, ai_voice{limit,used}}` (limit -1 = không giới hạn) và `quota {period, limit, used}` (= ai_voice, giữ tương thích). Cả `parse-gift`, `voice/segments`, `read-envelope` đều gọi `reserve`.
- Blueprint: BR12 (không tin quota client).
- Test: **Có** - `app.e2e-spec.ts` (voice: 15 lượt/ngày rồi 429; idempotent chỉ trừ 1; read-envelope tính vào `ai_photo`; BR-47 trial/Pro), `plan-limits.spec.ts`.
- Lưu ý: quota gắn với tài khoản guest theo `device_id` -> cài lại app/xoá dữ liệu = tài khoản guest mới (xem BR-23) kèm 20 ngày dùng thử mới. Kỳ UTC nên đổi ngày lúc 07:00 giờ VN.

### BR-22 - Trần AI toàn hệ thống mỗi ngày (công tắc ngắt chi phí)
- 3000 lượt/ngày cho **mọi** người dùng (`AI_GLOBAL_DAILY_LIMIT`; 0 = không giới hạn), hàng quota `__global__` kỳ `D<yymmdd>` UTC (`quotas.service.ts:11, 43-63`); hết -> 429 `ai_capacity`, và **không trừ** lượt của người dùng (`:89-93`); lỗi nhà cung cấp hoàn cả hai (`release()` tại `quotas.service.ts:107-110`).
- Test: **Có** - `security.e2e-spec.ts:96, 115`.

### BR-23 - Giới hạn tài khoản guest mới theo IP
- Tối đa 20 guest **mới**/IP/ngày (`NEW_GUESTS_PER_IP_PER_DAY`), quá -> 429 `too_many_new_accounts`; chỉ tính khi thực sự tạo tài khoản mới, thiết bị cũ đăng nhập lại không bị tính (`B:modules/auth/auth.service.ts:45-61, 63-78`). Bộ đếm nằm **trong bộ nhớ tiến trình** (reset khi restart, không chia sẻ giữa nhiều instance; tự dọn khi > 50.000 IP). `device_id` phải khớp `^[A-Za-z0-9-]{16,64}$` (`auth.dto.ts:6`). `trust proxy` chỉ bật khi production (`app.setup.ts:12`) để IP đúng sau Caddy/nginx.
- Test: **Có** - `security.e2e-spec.ts:85`.

### BR-24 - Giới hạn tốc độ
- Toàn cục 120 req/60 s (`config.ts:94-95`, `ThrottlerGuard` ở `app.module.ts:57`); riêng: `auth/guest` 10/phút (env `THROTTLE_GUEST_LIMIT`, `auth.controller.ts:22`), `auth/google` & preview & refresh 20/phút, `ai/parse-gift` 40/phút (`parse.controller.ts:25`), `ai/read-envelope` 20/phút (`:34`), `voice/segments` 40/phút (`voice.controller.ts:32`); `health` bỏ throttle. nginx: `limit_req` 300 r/m (API), 20 r/m (auth) (`backend/infra/nginx-giftflow-limits.conf:2-3`).
- Test: **Không** (e2e nâng giới hạn lên để chạy: `app.e2e-spec.ts:43, 52`).

### BR-25 - Firebase App Check
- Chế độ `off|monitor|enforce` (mặc định `off`): `enforce` -> thiếu/sai token 401 `app_check_failed`; `monitor` -> chỉ log thống kê tối đa 1 dòng/phút (`B:modules/app-check/app-check.guard.ts:27-43, 45-52`). Áp dụng cho `auth/guest`, `auth/google`, `auth/google/preview`, `ai/parse-gift`, `ai/read-envelope`, `voice/segments`; **không** áp dụng cho `auth/refresh`, các route dữ liệu thường, `export`.
- Verifier tự kiểm chữ ký RS256 bằng JWKS Firebase (cache 6 giờ), `iss/aud/exp`, và `sub` thuộc `APP_CHECK_APP_IDS` nếu cấu hình (`app-check.verifier.ts:15-17`); bật App Check mà thiếu `FIREBASE_PROJECT_NUMBER` -> không khởi động (`config.ts:125-127`).
- Client: chỉ Android; product = Play Integrity, flavor còn lại = debug provider (`app_check_service.dart:33-45`); token gắn header `x-firebase-appcheck` (`api_client.dart:176`).
- Test: **Có** - `security.e2e-spec.ts:39-79`, `app-check.verifier.spec.ts` (chữ ký giả, hết hạn, alg none/HS256, kid lạ, cache JWKS, app id, cấu hình).

### BR-26 - Xác thực, refresh token, JWT
- JWT access (`typ: 'access'`) bắt buộc; sai `typ`/hết hạn -> 401 (`jwt-auth.guard.ts`); refresh token 48 byte ngẫu nhiên, lưu **hash SHA-256**, mỗi token dùng một lần (xoay vòng), dùng lại token đã thu hồi -> thu hồi toàn bộ phiên + 401 `token_reuse`; thu hồi có điều kiện chống hai request đồng thời (`auth.service.ts:157-191`).
- `JWT_ACCESS_SECRET` >= 32 ký tự và không chứa `change-me` khi production, nếu không **không khởi động** (`config.ts:112-119`).
- Client: token ở `flutter_secure_storage`; 401 -> reauth một lần rồi gửi lại (`api_client.dart:102-119, 187-196`).
- Test: **Có** - `app.e2e-spec.ts:81` (guest + me + refresh xoay vòng, dùng lại bị thu hồi), `:75` (401 đúng shape lỗi). Không test `validateConfig` ngoài phần App Check.

### BR-27 - Đăng nhập Google và gộp dữ liệu guest
- `loginGoogle`: verify id_token; nếu có token guest hợp lệ và `merge=true` -> gộp (`events, gifts, voice_jobs, exports, plan items/guests, invitations`) sang tài khoản Google trong **một transaction**, giữ nguyên id, thu hồi refresh token guest (`auth.service.ts:84-154`); `merge=false` -> chỉ dùng dữ liệu tài khoản. `previewGoogle` không tạo tài khoản, không gộp, chỉ trả số lượng để app hỏi người dùng (`:129-145`).
- Client: `google_sync_dialog.dart`, `GoogleAuthService` (cần `GOOGLE_SERVER_CLIENT_ID`, nếu trống `isConfigured = false`).
- Test: **Có** - `sync.e2e-spec.ts:103-170`, `app.e2e-spec.ts:634`.

---

## D. Bảo mật, bí mật và riêng tư

### BR-28 - Chính sách bí mật (secrets)
- API key AI **chỉ** ở env backend (`.env` quyền 600 trên VPS); không có trong app/git; `.env` bị ignore trừ `.env.example` (`.gitignore`); `google-services.json`, `key.properties`, `*.jks`, `build_secrets.json`, `build_auth.json` bị git-ignore (`mobile/.gitignore`), đã kiểm `git ls-files` không có file nào trong số này bị theo dõi. `APPCHECK_DEBUG_TOKEN` chỉ truyền lúc build cho flavor không phải product (`mobile/tool/build/build_helper.py:216-217`). Google **Web client ID** không phải bí mật và được hard-code làm mặc định ở `build_helper.py:219`.
- Không log header `Authorization` hay body của provider (`B:modules/ai/providers.ts:20`); không log ảnh/transcript/tên (`parse.service.ts:121-122`, `envelope.service.ts:8-12`). `mobile/CLAUDE.md`: không commit keystore/mật khẩu/token/service account.
- Test: **Không** (chính sách quy trình). Lưu ý `build_run.log` (gốc repo) đang được commit.

### BR-29 - Riêng tư và PII
- Audit log chỉ lưu khoá kỹ thuật `status, amount_vnd, event_id, source, deleted` - **không** tên khách/transcript (`B:modules/audit/audit.service.ts:7-14`); audit lỗi không làm hỏng nghiệp vụ.
- Transcript: lưu theo `STORE_TRANSCRIPT` (mặc định **true**); cắt 1000 ký tự (`voice.service.ts:126`, `gifts.service.ts:191`); client luôn giữ transcript trong bản ghi local để thử lại. Không ghi nói gì vào log hệ thống (chuỗi `privacy_s3_b`).
- Lọc tìm kiếm không dấu dùng `search_key` (`gifts.service.ts:34-35`) - lưu dạng chuẩn hoá của tên/quan hệ/ghi chú.
- Test: **Một phần** - `app.e2e-spec.ts:598` (audit không chứa tên khách). Không test chính sách `STORE_TRANSCRIPT=false`.
- Lưu ý nội dung: chuỗi quyền riêng tư `rec_opt_privacy` và `privacy_body` (`M:xml_strings/values/strings.xml:199, 214`) vẫn nói "audio được gửi cho nhà cung cấp AI", trong khi `privacy_s2_b` nói chỉ gửi văn bản; **không có** chuỗi nào nói về ảnh phong bì được gửi cho dịch vụ AI.

### BR-30 - Xuất dữ liệu (Excel)
- Chỉ xuất bản ghi của chủ sở hữu, `deletedAt IS NULL`, mặc định chỉ `confirmed` (thêm `pending_review` + cột trạng thái khi `includePending`) (`B:modules/export/export.service.ts:42-50`); chống formula injection: giá trị bắt đầu bằng `= + - @ \t \r` được tiền tố `'` (`B:common/text.ts:23-25`, dùng ở `export.service.ts:67-71`); file có TTL 30 phút (`config.ts:97`, `export.service.ts:97`); tải qua `GET /v1/exports/:id` chỉ chủ sở hữu (`resolveDownload`).
- Blueprint: BR15.
- Test: **Có** - `app.e2e-spec.ts:553` (đối soát tổng, chống formula injection, tải về); mobile `utils_test.dart:23` (`TextUtils.excelSafe`).

### BR-31 - Cứng hoá HTTP
- `helmet`, bỏ `X-Powered-By`, CORS chỉ mở cho origin cấu hình (mặc định đóng), `ValidationPipe whitelist + forbidNonWhitelisted`, JSON body 100kb (trừ route phong bì 4MB), lỗi đồng nhất `{code, message, request_id}`; phản hồi `Cache-Control: no-store`; Swagger tắt ở production; nginx chỉ chuyển `/v1/*` và `/health/*` (`B:app.setup.ts:12-26`, `docs/SECURITY.md`).
- Test: **Có** - `security.e2e-spec.ts:130` (no-store, ẩn X-Powered-By), `app.e2e-spec.ts:75` (shape lỗi).

### BR-32 - Ràng buộc upload audio (đường legacy `/v1/voice/segments`)
- Cần file hoặc `transcript_text`; file <= 3 MB (multer `fileSize` + kiểm lại) -> 413; `duration_ms` DTO 300..120000 nhưng service từ chối > 30 giây (`audio_too_long`); nhận diện định dạng bằng magic bytes (m4a/wav/ogg/webm/mp3), không tin Content-Type -> 415 (`B:modules/voice/voice.service.ts:42-48`, `audio-sniff.ts`, `voice.dto.ts:15-16`, `voice.module.ts:25`); memory storage, không ghi audio ra đĩa.
- Test: **Có** - `app.e2e-spec.ts:476` (415/thiếu file), `:460` (văn bản không audio). App hiện không gọi endpoint này.

---

## E. Thông báo, nhắc lịch và widget

### BR-33 - Giờ im lặng (quiet hours)
- `QuietHours`: mặc định **tắt**, 22:00-07:00, cả 7 ngày; `days` = các thứ trong tuần mà khoảng im lặng **bắt đầu** (1 = Thứ 2 ... 7 = Chủ nhật); hỗ trợ qua nửa đêm; `startMin == endMin` -> không bao giờ im lặng; `adjust(t)` đẩy mốc trong khoảng im lặng tới `endMin` (qua ngày nếu cần) (`M:models/data_models/notif_prefs.dart:30-68`).
- Áp dụng: mọi nhắc lập lịch bị lùi ra khỏi giờ im lặng (`notification_service.dart:421`); thông báo "có tiền mừng mới" bị **bỏ hẳn** (không hoãn) khi đang im lặng hoặc tắt thông báo (`:291`). Thông báo ongoing trạng thái không bị ảnh hưởng.
- Test: **Một phần** - `mobile/test/notif_logic_test.dart:7-26` (`contains`: tắt, qua nửa đêm, chọn ngày); **không test `adjust()`** và không test áp dụng vào `planAll`.

### BR-34 - Hỏi đánh giá app (rate dialog)
- Điều kiện tự hỏi: chưa từng mở cửa hàng, số lần mở >= 5 (`promptAfterOpens`), và (chưa hỏi lần nào hoặc đã cách lần hỏi trước > 30 ngày `promptCooldown`) (`M:services/application/feedback_service.dart:19-20, 72-78`). Đếm mở app ở shell, chờ 6 giây và không hỏi khi tour đang chạy (`shell_screen.dart:62-67`). App chỉ ghi nhận "đã mở cửa hàng/email", không khẳng định "đã đánh giá/đã gửi" (`feedback_service.dart:13-15`).
- Ngoài ra có bottom sheet đánh giá hiện **một lần duy nhất** sau khi tour tab Trang chủ kết thúc (BR-44).
- Test: **Một phần** - `ui_screens_test.dart:316` (dựng dialog); `shouldAutoPrompt` không có test.

### BR-35 - Lập kế hoạch nhắc (reminder planning)
- `NotificationService.planAll(input, prefs, now)` thuần (`notification_service.dart:376-433`): `prefs.enabled=false` -> không nhắc; bỏ mọi mốc đã qua (`!at.isAfter(now)`).
  - Lời mời "đi mừng" còn `upcoming` có ngày giờ: **20:00 tối hôm trước** + (**3 giờ trước giờ diễn ra** nếu có giờ, ngược lại **08:00** ngày diễn ra) (`:439-473`); chỉ khi bật `remindEvent`.
  - Sự kiện của chính mình (chưa đóng, chưa xoá): 20:00 hôm trước + 08:00 ngày diễn ra (`:475-498`).
  - Công việc kế hoạch (khoản chi có `dueDate`, chưa `paid`, chưa xoá): 20:00 hôm trước + 08:00 ngày đến hạn (`:500-520`); khi bật `remindTask`.
  - Nhắc phong bì chờ duyệt: nếu `pendingCount > 0` và bật `remindEnvelope`: 20:00 hôm nay (nếu đã qua -> 20:00 ngày mai) (`:385-398`).
  - Báo cáo định kỳ (mặc định **tắt**): Thứ Hai tiếp theo 09:00, lặp hằng tuần (`:399-419`).
  - Mặc định: `enabled`, `remindEvent`, `remindTask`, `remindEnvelope` = true; `periodicReport` = false (`notif_prefs.dart:84-93`).
- Kỹ thuật: id từ `hashCode & 0x7fffff` x2 trong các dải 100000/20000000/40000000 (không đụng nhau theo thiết kế, **nhưng va chạm hash cùng dải vẫn có thể xảy ra**), `AndroidScheduleMode.inexactAllowWhileIdle` (không chính xác theo phút) (`:89-95, 361`); `scheduleAll` huỷ mọi nhắc id >= 100000 rồi lập lại (`:347-366`); kích hoạt lại qua `SurfaceUpdater` (debounce 1 s). Quyền thông báo Android 13+ chỉ hỏi một lần, từ chối -> tắt thông báo trạng thái (`shell_screen.dart:70-76`).
- Test: **Một phần** - `mobile/test/invitation_test.dart:56-90` (nhắc lời mời: 20:00 hôm trước + 3 giờ trước, 08:00 khi không giờ, bỏ mốc đã qua/đã đi, id không trùng). Không test nhắc sự kiện/công việc/phong bì/báo cáo tuần/`adjust` im lặng/`scheduleAll`.

---

## F. Kế hoạch, lịch đi mừng, tra cứu

### BR-36 - Kế hoạch sự kiện (chi phí và khách dự kiến) - tách khỏi tiền mừng
- Trạng thái khoản chi `planned|deposit|paid`; nếu client không gửi thì **suy ra**: `paid <= 0` -> planned; `paid >= planned` -> paid; còn lại deposit (`B:modules/plan/plan.service.ts:79`); client `PayStatus.derive` (chưa có giá dự kiến mà đã trả -> `deposit`, không coi là đã trả) (`M:models/data_models/plan_models.dart:80-83`). Tiền kế hoạch 0..2.000.000.000 (`plan.dto.ts:35, 41, 43`). Khách dự kiến: trạng thái mời `planned|invited|confirmed|declined`, `party_size` 1..50 (`plan.dto.ts:33, 59`), tổng người **loại trừ khách từ chối** (`plan.service.ts:205-213`). Tổng hợp kế hoạch **không** dính tiền mừng (`app.e2e-spec.ts:395`).
- Test: **Có** - `mobile/test/plan_logic_test.dart`, `app.e2e-spec.ts:324-460`.

### BR-37 - Lịch đi mừng (invitations)
- Trạng thái `upcoming|attended|skipped` (`B:modules/invitations/invitations.dto.ts:5`; `M:models/data_models/invitation.dart:96`); chỉ `upcoming` có nhắc; tiền dự định/đã mừng 0..2.000.000.000 (`invitations.dto.ts:18-19`); danh sách sắp theo ngày giờ tăng dần.
- Test: **Có** - `sync.e2e-spec.ts:61-101`, `mobile/test/invitation_test.dart`.

### BR-38 - Phân trang và tìm kiếm danh sách tiền mừng
- `limit` 1..200 (mặc định 50), keyset cursor theo `(created_at, id)`, cursor sai -> 400 `invalid_cursor`; tìm kiếm không dấu (`fold`), tối đa 100 ký tự, bỏ `% _` khỏi mẫu LIKE; lọc `status`, `side`, `relationship` (rỗng = chưa có quan hệ), `include_deleted` (`gifts.dto.ts:63-70`, `gifts.service.ts:72-118`).
- Test: **Có** - `app.e2e-spec.ts:520`.

---

## G. Trải nghiệm và nền tảng

### BR-39 - Tour lần đầu theo từng tab
- Mỗi tab có cờ riêng `tour_seen_tab_<i>` (`M:tour/tour_controller.dart`), chỉ chạy khi mở tab đó; đánh giá app không chen vào lúc tour chạy (BR-34). Test: **Không**.

### BR-40 - Ngôn ngữ
- Thứ tự: lựa chọn đã lưu -> ngôn ngữ máy -> `en_US`; 16 locale hỗ trợ (`M:utils/app_localize.dart:17-26`, `configs/locale_config.dart`). Chuỗi mới bắt buộc có trong `values` và `values-vi` (`tool/check_strings.py`). Test: **Có** - `ui_screens_test.dart:328` (`AppLocalize.resolve`), `:303` (màn chọn ngôn ngữ).

### BR-41 - IAP chỉ là demo
- `PremiumScreen` (Gift Voice Pro, F-15) lưu gói "đã mua" (`basic`/`pro`, theo BR-47; bản cũ dùng `monthly`/`yearly`) vào `PrefConst.iapDemoPlan` cục bộ; giá trị lạ (vd. `lifetime`, `monthly`, `yearly` của bản cũ) bị bỏ qua; không có hoá đơn/entitlement; server luôn tạo `plan: 'free'` (`auth.service.ts:70, 98`) và quota không phụ thuộc gói. Test: **Một phần** - `ui_screens_test.dart` (UI màn Premium: tiêu đề, thứ tự gói, không còn Trọn đời).

### BR-42 - Lược đồ dữ liệu và migration
- Client sqflite `Schema.version = 4` (`M:services/storage/schema.dart:5`); server production dùng migration (`synchronize: false`, `migrationsRun: true`, `B:database/database.config.ts:28-29`), 4 migration (`database/migrations/`). Test: **Một phần** - `mobile/test/db_migration_test.dart:16` (chỉ v2->v3; v3->v4 chưa test), backend chạy e2e trên sql.js `synchronize` nên **không** kiểm migration Postgres.

### BR-43 - Sự kiện hiện hành (active event)
- `EventController.active` là sự kiện duy nhất mà Trang chủ, tab Danh sách, ghi âm, quét AI và nhập nhanh ghi/đọc. Mọi bản ghi mới thuộc sự kiện này (BR-01, BR-09: sự kiện đã đóng không nhận bản ghi mới).
- Chọn mặc định (khi chưa có lựa chọn thủ công hoặc sự kiện đã chọn bị xoá), `pickDefaultEvent` (`M:utils/event_pick.dart`): (1) sự kiện **đang diễn ra** (`phaseOn == ongoing`; nhiều cái thì ngày diễn ra mới nhất); (2) nếu không có → sự kiện **sắp diễn ra gần nhất**; (3) nếu không có → sự kiện **đã kết thúc gần nhất**; không có sự kiện nào → `null`.
- Lựa chọn thủ công (sheet "Đổi sự kiện", tạo sự kiện mới) đặt cờ `PrefConst.activeEventPinned` và được giữ cho tới khi sự kiện đó bị xoá; khi đó quay về chọn mặc định. Test: **Có** - `mobile/test/event_pick_test.dart`.

### BR-44 - Bottom sheet đánh giá sau tour (một lần)
- Khi tour của tab Trang chủ (tab 0) kết thúc (xong hoặc bỏ qua) và `PrefConst.rateSheetShown` chưa đặt và chưa từng mở cửa hàng (`rateStoreOpenedAt == 0`) → hiện `showRateAppSheet()` đúng một lần rồi đặt cờ + `markRatePrompted()` (để dialog tự hỏi BR-34 áp cooldown). Test: **Có** - `mobile/test/rate_sheet_test.dart`.

### BR-45 - Quảng cáo AdMob (F-16)
- Nền: gói dùng chung `dsp_base` (không phải `asc_common`). Lớp riêng của app: `services/application/app_ads.dart`, `configs/ads_config.dart`.
- Id: chỉ bản **product** dùng ad unit thật (`AdsConfig`); mọi flavor khác và `kDebugMode` dùng id test của Google (`DspAdsConfig.isAdTestIds`). Không bao giờ phát hành dev/alpha với id thật (Google có thể khoá tài khoản).
- Ẩn **toàn bộ** ads (`DspAdsConfig.isHideAd`) khi: flavor alpha; đã mua Pro (`AppAds.isPremium`); Remote Config `ads_enabled` = false; người dùng EEA chưa/không đồng ý (UMP); SDK chưa khởi động xong. Mọi ad widget/service tự kiểm tra cờ này.
- Vị trí và tần suất: banner chung dưới đáy, ẩn ở splash/ngôn ngữ/onboarding/Premium/đăng nhập, chỉ chiếm chỗ khi đã tải, no-fill thì hỏi lại 30s→5 phút; interstitial sau splash (chờ ≤5s, bỏ qua nếu chưa tải); native thẻ ở màn ngôn ngữ lần đầu; native toàn màn hình (đếm ngược 6s rồi nút X) khi đóng Premium trong luồng onboarding (sau onboarding vào thẳng Premium, không chèn quảng cáo giữa chừng); interstitial **sau khi xong việc** (quay về Trang chủ từ giftEdit/eventEdit/eventDetail/statistics/export/plan/invitations), tối thiểu 3 phút giữa hai interstitial (tính cả splash) và tối đa 5 lần/ngày (`PrefConst.adsActionInterDaily`).
- **Kịch bản hiện quảng cáo** (bản Free/Basic; Pro và alpha không có):
| Thời điểm | Loại | Điều kiện |
|---|---|---|
| Mở app (người dùng cũ) sau splash | Interstitial `Inter_Splash` | Chờ tải tối đa 5s, chưa tải thì bỏ qua; tính vào khoảng cách 3 phút |
| Mở app lần đầu, màn chọn ngôn ngữ | Native thẻ `NA_Language` | Chỉ lần đầu |
| Onboarding trang 3 (trang cuối) | Native thẻ `NA_Onboarding` (`ca-app-pub-2444258853804467/8074281072`) | Chỉ lần đầu; bố cục 1 hàng (chấm + nút Bắt đầu) khi ads bật |
| Hết onboarding / đóng Premium trong luồng onboarding | Native toàn màn hình `FSN_open_6s` | Đếm ngược 6s rồi mới có nút X |
| Mọi màn chính (Trang chủ, tab, chi tiết...) | Banner `Banner_all` dưới đáy | Ẩn ở splash/ngôn ngữ/onboarding/Premium/đăng nhập/màn FSN; chỉ chiếm chỗ khi đã tải; ẩn khi bàn phím mở |
| Quay về Trang chủ từ giftEdit / eventEdit / eventDetail / statistics / export / plan / invitations | Interstitial `Inter_Action` | Cách interstitial trước >= 3 phút và tối đa 5 lần/ngày; không chen khi ghi âm/quét/nhập liệu |
- **Không hiện interstitial khi:** chuyển tab dưới (Trang chủ/Sự kiện/Danh sách/Cá nhân; tab không phải route), mở/đóng bottom sheet và dialog, vào màn con rồi bấm Back về màn không thuộc danh sách "xong việc". Vì vậy "đổi màn qua lại" thường chỉ thấy banner, không thấy toàn màn hình.
- Cấm chen quảng cáo khi người dùng đang ghi âm / quét phong bì / nhập liệu.
- Test: **Không** (phụ thuộc SDK + mạng); kiểm tay trên bản dev bằng id test.

### BR-46 - IAP thật (kế hoạch, CHƯA làm)
- Hiện vẫn theo BR-41 (demo). Khi bán thật: `in_app_purchase` + Google Play Billing; product ID `monthly`/`yearly` khai báo ở Play Console khớp code; **quyền Pro lưu theo tài khoản ở backend** sau khi xác minh giao dịch bằng Google Play Developer API (service account), không tin cờ cục bộ; phải có "khôi phục giao dịch", xử lý hết hạn/huỷ/hoàn tiền; `AppAds.isPremium` đọc quyền Pro thật. Điều kiện chạy: Play Console + hồ sơ thanh toán + AAB đã lên Internal testing + tài khoản license tester.

### BR-47 - Gói Free / Basic / Pro và hạn mức (đã code: backend + client + Play Billing; cần cấu hình Play Console để chạy thật)
Cả ba gói có **đủ tính năng**; chỉ khác hạn mức (chốt lại 2026-12-08):
| | Free (mặc định) | Basic | Pro |
|---|---|---|---|
| Giá | 0đ - **dùng thử 20 ngày** kể từ lúc tạo tài khoản | **39.000đ / tháng** | **69.000đ / tháng** (đã giảm 20%) |
| Quảng cáo | Có | Có | **Không** |
| Số phong bì tối đa (tổng mọi sự kiện) | **30** | **150** | **500** |
| Quét phong bì bằng AI | **5 lần / ngày** | **10 lần / ngày** | **30 lần / ngày** |
| Ghi tiền mừng bằng giọng AI | **15 lượt / ngày** | **30 lượt / ngày** | **Không giới hạn** |
- **Hết 20 ngày dùng thử (Free):** `QuotasService.trialOf` (từ `users.created_at`, `FREE_TRIAL_DAYS`=20) -> hạn mức = `EXPIRED_LIMITS` (0 phong bì mới, 0 AI): thêm phong bì -> 403 `trial_expired`; AI -> 403 `trial_expired`; **vẫn xem/sửa/xuất dữ liệu cũ**; mua Basic/Pro thì dùng tiếp ngay. Quét phong bì ở client rơi về đọc OCR trên máy. `GET /me` trả `trial_ends_at`, `trial_expired`; client cache `PrefConst.trialEndsAtMs` (`PlanService.trialExpired/trialDaysLeft`), chặn sớm ở `GiftController.ensureCapacity` và `PlanService.ensureAi`.
- Hạn mức voice/ảnh còn lại **hôm nay** hiển thị ở màn Premium (gói đang dùng).
- **Không bán gói năm** (tạm thời). Gói đổi ngay giữa tháng có hiệu lực ngay (hạn mức đồng bộ theo gói).
- `AppAds.isPremium` chỉ đúng với **Pro**. Gói lưu client ở `PrefConst.iapDemoPlan` ('' = free) chỉ là **cache**; nguồn sự thật là server (`GET /v1/me` -> `plan`, `plan_expires_at`), `PlanService.syncFromServer` đồng bộ khi mở app/màn Premium.
- **Thanh toán thật (đã code):** đăng ký tháng qua Google Play Billing. Product ID mặc định `giftflow_basic_monthly`, `giftflow_pro_monthly` (đổi bằng `PLAY_BASIC_PRODUCT_ID`/`PLAY_PRO_PRODUCT_ID` phía server và `AppConfig.playBasicProductId/playProProductId` phía app; phải khớp Play Console, nên để cùng 1 subscription group để nâng/hạ cấp). App mua -> gửi `POST /v1/billing/verify {product_id, purchase_token}` -> server gọi Google Play Developer API (`purchases.subscriptionsv2.get`, service account `PLAY_SERVICE_ACCOUNT` là JSON hoặc đường dẫn file, cần quyền xem dữ liệu tài chính/đơn hàng trong Play Console) -> nếu ACTIVE / GRACE_PERIOD / CANCELED-còn-hạn thì đặt `users.plan` + `plan_expires_at` + `play_purchase_token`, acknowledge giao dịch. Hết hạn -> `QuotasService.planOf` tự coi là Free. Một purchase token chỉ gắn một tài khoản (409 `purchase_used`).
- Gia hạn/khôi phục: app gọi `restorePurchases` mỗi lần mở -> server xác minh lại và cập nhật hạn. Chưa có RTDN (Pub/Sub) nên huỷ/hoàn tiền chỉ có hiệu lực khi hết hạn hoặc khi app mở lại. `PUT /v1/me/plan` chỉ còn cho bản dev/test (`DEMO_PLAN_ENABLED=true`, mặc định **false**).
- Backend (nguồn sự thật): `plan-limits.ts`, `QuotasService.reserve(owner, 'photo'|'voice')` -> 403 `trial_expired` / 429 `quota_exceeded`; `GiftsService` chặn thêm mới -> 403 `gift_limit_reached`; `GET /me` trả `limits`. Client: `PlanService.ensureAi()` chặn mic khi hết dùng thử/hết lượt hôm nay, quét phong bì rơi về OCR máy khi hết dùng thử, `GiftController.ensureCapacity()` chặn thêm phong bì thứ N+1 (vẫn xem/sửa/xuất).
- Chưa làm: RTDN (thông báo huỷ/hoàn tiền thời gian thực), kích thước tối đa ảnh/voice.

---

## Phụ lục: ánh xạ Blueprint BR01-BR15 -> trạng thái code

| Blueprint | Nội dung rút gọn | Trong tài liệu này | Hiện trạng |
|---|---|---|---|
| BR01 | Mỗi record 1 event + owner | BR-01 | Đạt, có test |
| BR02 | Tiền nguyên, > 0, dưới trần | BR-02/03 | Đạt; trần là `<=`; DTO cho 0 ở trạng thái chờ |
| BR03 | Phân biệt transcript và dữ liệu trích | BR-29/BR-18 | `transcript` lưu kèm bản ghi (nếu `STORE_TRANSCRIPT`); không lưu `raw_transcript` riêng, `warnings` chỉ ở client/`VoiceJob` |
| BR04 | Trạng thái | BR-04 | Khác blueprint: `deleted` -> `deletedAt`; `failed/processing` chỉ ở client |
| BR05 | Tên rỗng/tiền mơ hồ -> pending | BR-06/BR-18 | Đạt; "năm trăm" nay = 500.000 (không còn mơ hồ) |
| BR06 | Cảnh báo trùng | BR-07 | Đạt, thiếu test biên/client |
| BR07 | request_id idempotent | BR-08 | Đạt |
| BR08 | Đổi event khi mic chạy | BR-11 | Đạt bằng cách thiết kế UI, không có test |
| BR09 | Không xoá vĩnh viễn ngay | BR-12 | Xoá mềm đạt; **xoá thật theo yêu cầu chưa có** |
| BR10 | Tổng = SUM confirmed | BR-05 | Đạt, có test |
| BR11 | Offline | BR-15 | Đạt, không có test |
| BR12 | Quota server | BR-21..23 | Đạt, mở rộng thêm trần toàn hệ thống + IP |
| BR13 | Undo bản ghi vừa thêm | BR-12 | Đạt, không có test |
| BR14 | "Khách chưa rõ" chỉ pending | BR-06 | Tên rỗng + pending, không bịa tên |
| BR15 | Export chỉ dữ liệu có quyền, TTL | BR-30 | Đạt, có test |

## BR-48 - Đa tiền tệ theo sự kiện và giọng nói theo ngôn ngữ (F-17)
- Mỗi sự kiện có **một** tiền tệ ISO 4217 (`events.currency`, mặc định `VND`; lời mời `invitations.currency`). Chỉ đổi được khi sự kiện chưa có dữ liệu tiền. Số tiền là số nguyên theo đơn vị chính (không xu); tên cột `amount_vnd`/`*_vnd` giữ nguyên, nghĩa "theo tiền của sự kiện". Trần số tiền theo từng tiền (`backend/src/common/currency.ts`, `mobile/lib/configs/currency_config.dart`).
- Tổng xuyên sự kiện nhóm theo tiền, không cộng lẫn.
- Giọng nói: STT theo ngôn ngữ app; `parse-gift` / `voice/segments` nhận `locale` (BCP-47), tiền lấy từ sự kiện. Bộ đọc số xác định theo ngôn ngữ (`ai/amount/`): vi, en, ko, ja, zh, id (đợt 1); ngôn ngữ khác chỉ đọc chữ số + LLM (đợt 2). Luật "số trần 10..999 = nghìn" chỉ cho VND/IDR.
- Người nói nêu tiền khác tiền sự kiện (F-17b, đã duyệt 2026-12-09): đọc số theo tiền người nói (không nhân nghìn), **quy đổi theo tỷ giá** sang tiền sự kiện, cảnh báo `currency_converted`, luôn `needs_review` (không bao giờ tự lưu). Trả `data.fx` {from,to,original_amount,rate,as_of,source}; app lưu `fx:<từ>:<gốc>:<tỷ giá>:<ngày>` trong `warnings` của quà để đối soát và màn duyệt có nút "Giữ nguyên số gốc". Tỷ giá: API `FX_API_URL` (mặc định open.er-api.com), cache 12 giờ, lỗi mạng dùng cache cũ, chưa có cache dùng bảng tĩnh `STATIC_PER_USD`; tiền lạ/không có tỷ giá -> giữ số + `currency_mismatch` như BR-48 cũ. Làm tròn: VND/IDR/KRW/IRR tròn nghìn, tiền khác tròn số nguyên. "đô"/"đồ" đứng một mình sau số **nhỏ** (đọc ra <= trần USD 50.000, vd "100 đô") là USD vì STT hay bỏ "la"; sau số lớn ("hai triệu đô") là đồng. Cảnh báo `currency_mismatch` do LLM tự thêm bị bỏ, chỉ tin phát hiện xác định ở server. Client không gửi `locale`/`currency` ứng xử như cũ (vi/VND).
- Test: **Có** - `amount.spec.ts`, `ai.service.spec.ts` (F-17), `currency_test.dart`, `speech_logic_test.dart`, `db_migration_test.dart`.
