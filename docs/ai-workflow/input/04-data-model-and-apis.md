# 04 - Data Model & APIs (Gift Voice)

Nguồn đã đối chiếu code: `backend/src/database/entities/index.ts`, `backend/src/database/migrations/*`, `backend/src/modules/**`, `backend/src/config/config.ts`, `backend/src/app.setup.ts`, `mobile/lib/services/storage/{schema,database_helper}.dart`, `mobile/lib/repository/outbox_repository.dart`, `mobile/lib/services/application/{sync_service,api_client}.dart`.

---------------------------------------------------------------------------
## 1. Server data model (NestJS + TypeORM)

### 1.1 Hạ tầng DB
- Prod: PostgreSQL (`DB_TYPE=postgres`, cần `DATABASE_URL`), `migrationsRun: true`, `synchronize: false`. Dev/test: `sql.js` (mặc định, file `SQLJS_FILE=./data/giftflow.sqlite`, hoặc `:memory:`), `synchronize: true`.
- Entities viết "portable" (không jsonb/timestamptz). `SnakeNamingStrategy`: thuộc tính camelCase -> cột snake_case. Thời gian là `timestamp` (không timezone) ở PG.
- **Không có FOREIGN KEY nào** (mọi `*_id` là `varchar(36)`/uuid thường; ràng buộc sở hữu/tồn tại kiểm ở service). Không cascade: xoá mềm event KHÔNG xoá mềm gifts/plan con.
- Mọi bảng dữ liệu người dùng có `owner_id`; mọi truy vấn lọc theo `owner_id` (không thuộc owner -> 404, chống IDOR). Xoá = soft delete (`deleted_at`), trừ `refresh_tokens`/`export_jobs` (xoá thật).
- Migrations (4): `1730000000000-init-schema` (users, refresh_tokens, events, gifts, voice_jobs, audit_logs, usage_quotas, export_jobs; extension `uuid-ossp`), `...001-add-gift-side` (gifts.side), `...002-add-planning` (events.budget_vnd, plan_items, plan_guests), `...003-add-invitations` (invitations).

### 1.2 Bảng

**users** (`uq_users_provider` UNIQUE(auth_provider, provider_user_id))
| cột | kiểu | ghi chú |
|---|---|---|
| id | uuid PK (uuid_v4) | |
| auth_provider | varchar(20) NN | `guest` \| `google` |
| provider_user_id | varchar(128) NN | guest: sha256(`guest:`+device_id); google: `sub` |
| display_name | varchar(100) null | |
| plan | varchar(20) NN default `free` | |
| created_at | timestamp NN default now() | |

**refresh_tokens**: id uuid PK; user_id varchar(36) NN (idx `idx_refresh_user`); token_hash varchar(64) NN (UNIQUE `uq_refresh_hash`, sha256 của token); expires_at NN; revoked_at null; created_at NN.

**events** (idx `idx_events_owner_date`(owner_id, event_date))
id varchar(36) PK (client có thể sinh UUID); owner_id varchar(36) NN; name varchar(200) NN; type varchar(30) NN default `wedding` (wedding|engagement|birthday|housewarming|baby_month|other); event_date varchar(10) NN (`YYYY-MM-DD`); location varchar(300) null; status varchar(20) NN default `active` (active|closed); budget_vnd integer null (migration 002); created_at, updated_at timestamp NN; deleted_at null.

**gifts** (tiền mừng NHẬN; UNIQUE `uq_gifts_owner_request`(owner_id, client_request_id); idx `idx_gifts_event_status`(event_id,status); idx `idx_gifts_event_created`(event_id, created_at, id))
id varchar(36) PK; event_id NN; owner_id NN; guest_name varchar(200) NN default ''; relationship_label varchar(100) null; amount_vnd integer NN default 0; note varchar(1000) null; status varchar(20) NN (server chỉ lưu `confirmed` | `pending_review`; `processing`/`failed` chỉ ở client); source varchar(10) NN default `manual` (voice|manual); transcript varchar(1000) null; side varchar(10) NN default `mine` (mine|parents; migration 001); client_request_id varchar(36) NN (luôn = id khi insert); search_key varchar(1400) NN default '' (fold không dấu của tên+quan hệ+ghi chú); created_at, updated_at NN; deleted_at null.

**voice_jobs** (UNIQUE `uq_voice_owner_request`(owner_id, request_id)) - dùng cho cả `/voice/segments` và `/ai/parse-gift`
id uuid PK; owner_id; event_id; request_id varchar(36) NN; duration_ms integer default 0; provider varchar(30) default `mock`; state varchar(20) NN (processing|confirmed|pending_review|failed); warning_codes varchar(500) default ''; response_json text null (phản hồi đã trả, phát lại khi trùng request_id); token_usage integer null; created_at.

**audit_logs** (idx `idx_audit_actor`(actor_id, created_at)): id uuid; actor_id; entity_type varchar(30); entity_id varchar(36); action varchar(30); before_json/after_json text null (đã che PII: không lưu tên khách); created_at.

**usage_quotas** (UNIQUE `uq_quota_owner_period`(owner_id, period)): id uuid; owner_id varchar(36); period varchar(7) (`D`+yymmdd UTC cho user (quota AI theo ngày; dòng cũ dạng `YYYY-MM` không còn dùng); `D`+yymmdd cho bản ghi toàn hệ thống với owner_id=`__global__`); quota_limit integer NN; used integer NN default 0.

**export_jobs** (idx `idx_export_owner`): id uuid PK (= tên file); owner_id; event_id; file_path varchar(300); file_name varchar(200); rows integer; confirmed_total integer; expires_at NN; created_at.

**plan_items** (khoản chi kế hoạch; idx `idx_plan_items_event`(event_id, category))
id varchar(36) PK; event_id; owner_id; category varchar(30) NN (venue|catering|attire|makeup|photo|decor|invitation|ceremony|ring|transport|entertainment|honeymoon|other); name varchar(200); planned_vnd integer default 0; paid_vnd integer default 0; status varchar(12) default `planned` (planned|deposit|paid); vendor varchar(200) null; due_date varchar(10) null; note varchar(1000) null; created_at, updated_at, deleted_at.

**plan_guests** (khách mời dự kiến; idx `idx_plan_guests_event`(event_id, invite_status))
id varchar(36) PK; event_id; owner_id; name varchar(200) NN; relationship varchar(100) null; side varchar(10) default `mine`; party_size integer default 1; invite_status varchar(12) default `planned` (planned|invited|confirmed|declined); phone varchar(30) null; note varchar(1000) null; search_key varchar(400) default ''; created_at, updated_at, deleted_at.

**invitations** (lịch đi mừng - sự kiện của NGƯỜI KHÁC; idx `idx_invitations_owner_date`(owner_id, event_date); KHÔNG có event_id)
id varchar(36) PK; owner_id; person_name varchar(200) NN; relationship varchar(100) null; occasion varchar(30) default `wedding` (wedding|engagement|birthday|housewarming|baby_month|other); event_date varchar(10) NN; event_time varchar(5) null (HH:mm); location varchar(300) null; planned_vnd integer default 0; given_vnd integer default 0; status varchar(12) default `upcoming` (upcoming|attended|skipped); note varchar(1000) null; search_key varchar(400) default ''; created_at, updated_at, deleted_at.

### 1.3 Quan hệ logic (không FK)
users 1-n events/gifts/plan_items/plan_guests/invitations/voice_jobs/export_jobs/refresh_tokens (qua owner_id/user_id); events 1-n gifts, plan_items, plan_guests, voice_jobs, export_jobs (qua event_id). Gộp tài khoản (`mergeGuest`): đổi `owner_id` guest -> google cho GiftEvent, Gift, VoiceJob, ExportJob, PlanItem, PlanGuest, Invitation (transaction) và thu hồi refresh token của guest (UsageQuota, AuditLog không chuyển).

### 1.4 Quy tắc nghiệp vụ gắn với dữ liệu
- Tiền: số nguyên VND. DTO trần cứng 2.000.000.000; trần cấu hình `MAX_AMOUNT_VND` (mặc định 1.000.000.000) kiểm lại ở service gifts (`amount_out_of_range`). `confirmed` bắt buộc amount>0 (`amount_invalid`) và tên không rỗng (`name_required`).
- Thống kê: tổng = SUM(amount_vnd) của `confirmed` chưa xoá; `pending_review` tách riêng. Plan/Invitations không bao giờ cộng vào tiền mừng.
- Nghi trùng (BR06): cùng owner+event, cùng amount, tên fold-bằng-nhau, `created_at` trong `DUPLICATE_WINDOW_MINUTES` (10) -> warning `possible_duplicate`, ép `pending_review`.

---------------------------------------------------------------------------
## 2. Mobile local SQLite (sqflite, file `gift_flow.db`)

`Schema.version = 4`. `DatabaseHelper._open`: `onCreate` tạo toàn bộ schema mới nhất; `onUpgrade(from,to)` chạy tuần tự theo `from`.
| version | thay đổi |
|---|---|
| v1 | events, gifts (không có `side`), outbox + index (suy từ migration: v1 = bảng gốc, không có mã tạo riêng trong `Schema`) |
| v2 | `ALTER TABLE gifts ADD COLUMN side TEXT NOT NULL DEFAULT 'mine'` |
| v3 | `events.budget_vnd INTEGER`; bảng `plan_items`, `plan_guests` + 2 index |
| v4 | bảng `invitations` + `idx_invitations_date` |
(Thứ tự trong code: `from<2` -> V2; `from<4` -> invitations; `from<3` -> V3 - hoạt động đúng vì các khối độc lập.)

Thời gian lưu **INTEGER epoch ms** (khác server: timestamp). Cột `synced INTEGER` (0/1) ở events/gifts/plan_items/plan_guests/invitations; xoá mềm bằng `deleted_at`.

| bảng | cột (khác/ngoài server) | index |
|---|---|---|
| events | id TEXT PK, name, type, event_date, location, status, budget_vnd, created_at, updated_at, deleted_at, synced | - |
| gifts | id PK, event_id, guest_name, **relationship** (server: relationship_label), amount_vnd, note, status (processing\|pending_review\|confirmed\|failed), source, transcript, **warnings**, **error_message** (chỉ local), created_at, updated_at, deleted_at, synced, search_key, side | `idx_gifts_event_status`(event_id,status), `idx_gifts_created`(event_id, created_at DESC) |
| plan_items | như server (không owner_id), synced | `idx_plan_items_event`(event_id, category) |
| plan_guests | như server, search_key, synced | `idx_plan_guests_event`(event_id, invite_status) |
| invitations | như server, search_key, synced | `idx_invitations_date`(event_date) |
| outbox | id INTEGER PK AUTOINCREMENT, entity TEXT, entity_id TEXT, action TEXT, created_at INTEGER, attempts INTEGER default 0, last_error TEXT | UNIQUE `idx_outbox_entity`(entity, entity_id) |

Không có `owner_id` local (DB một người dùng; `clearAll()` xoá toàn bộ gồm outbox). `countLocal()` đếm events/gifts/plan_items/plan_guests/invitations chưa xoá (dùng cho hộp thoại đăng nhập Google).

### 2.1 Outbox & đồng bộ (`OutboxRepository`, `SyncService`)
- **Ghi local-first**: repository ghi bảng + `outbox.enqueue(entity, id, action)` trong CÙNG transaction. Entity: `event | gift | plan_item | plan_guest | invitation`. Action: `upsert | delete`.
- **Khử trùng lặp / trạng thái cuối**: UNIQUE(entity, entity_id) + `ConflictAlgorithm.replace` -> mỗi bản ghi tối đa 1 dòng outbox (lần enqueue sau thay thế, reset `attempts=0`). Lúc đẩy, đọc trạng thái hiện tại từ bảng; nếu `deleted_at != null` hoặc action=delete -> gọi DELETE.
- **Idempotency key** = id bản ghi (UUID v4 do client sinh) trong path `PUT /v1/<resource>/:id`; server upsert theo id. Với AI: `request_id` = id gift cục bộ (parse-gift trả lại kết quả cũ, không trừ quota lần 2).
- **Thứ tự đẩy**: `ORDER BY CASE entity WHEN 'event' THEN 0 ELSE 1 END, id ASC`, `limit 50`, chỉ dòng `attempts < 6`.
- **Kích hoạt**: `schedule()` sau mỗi lần ghi (debounce 2s); khi mạng trở lại; timer 30s khi `online=false`; `sync(force:true)` ("Đồng bộ ngay") gọi `resetAttempts()`. Một lượt `sync` chạy vòng lặp lấy batch tới khi rỗng hoặc không tiến triển; `ensureAuth()` trước.
- **Xử lý lỗi**: `ApiException` (4xx/5xx) trên 1 dòng -> `markFailed` (attempts+1, last_error=`"<status> <code>"`), tiếp tục dòng khác; `NetworkException` -> dừng cả lượt, `online=false`, giữ nguyên outbox; lỗi khác -> `lastError`. DELETE trả 404 được bỏ qua (`_ignore404`). Thành công -> `remove(outbox.id)` + `markSynced(id, updatedAt)`.
- **Không đẩy** gift `processing`/`failed` (chưa là dữ liệu thật): `_push` return không lỗi -> dòng outbox bị xoá (sẽ enqueue lại khi gift đổi trạng thái qua `save`).
- **Conflict (last-write-wins theo `updated_at`)**: client gửi `updated_at` (UTC ISO). Server: nếu `incoming < existing.updated_at` -> bỏ ghi, trả bản server; ngược lại ghi đè và set `deleted_at=null` (upsert = hoàn tác xoá). Client khi kéo về (`upsertFromServer`): bỏ qua nếu bản local `updated_at` mới hơn (`isAfter`), ngược lại `replace` và `synced=1`. DELETE server: soft delete, `updated_at = deleted_at = now` (server clock). Dựa vào đồng hồ client (không có version/vector).
- **Restore** (`restoreFromServer`, dùng khi đăng nhập Google / Cài đặt): GET events -> mỗi event: plan items, plan guests, gifts phân trang (`limit=200`, `include_deleted=true`, theo `next_cursor`) ; rồi invitations. Lưu ý: events/plan/invitations gọi KHÔNG kèm `include_deleted` (không khôi phục bản đã xoá), riêng gifts kèm `include_deleted=true` (khôi phục cả tombstone). Tăng `dataVersion` để UI reload.

---------------------------------------------------------------------------
## 3. REST API catalogue (base: `/v1` trừ `/health`)

### 3.1 Cross-cutting
- **Auth**: `JwtAuthGuard` = header `Authorization: Bearer <access JWT>` (payload `{sub, typ:'access'}`; TTL `JWT_ACCESS_TTL_SECONDS`=900s). Thiếu/sai -> 401 `unauthorized`. Chỉ `/v1/auth/*`, `/health/*` không cần JWT.
- **App Check** (`AppCheckGuard`, header `X-Firebase-AppCheck`, `APP_CHECK_MODE` = off|monitor|enforce; mặc định off; cần `FIREBASE_PROJECT_NUMBER` khi bật). `enforce` + thiếu/sai token -> 401 `app_check_failed`. Chỉ áp cho: `POST auth/guest`, `auth/google`, `auth/google/preview`, `voice/segments`, `ai/parse-gift`, `ai/read-envelope`.
- **Validation**: global `ValidationPipe({whitelist:true, forbidNonWhitelisted:true, transform:true})` -> field lạ bị 400; lỗi trường trả `{code:'validation_error', message:'Dữ liệu không hợp lệ', details:[...]}`. Mọi `:id`/`:eventId` dùng `ParseUUIDPipe` (sai UUID -> 400).
- **Body size**: JSON 100kb mặc định; `/v1/ai/read-envelope` 4mb (vượt -> 413 `payload_too_large`). Helmet bật, CORS chỉ theo `CORS_ORIGINS` (rỗng = tắt), `Cache-Control: no-store`.
- **Rate limit** (`ThrottlerGuard` toàn cục, theo IP): mặc định `THROTTLE_LIMIT`=120 / `THROTTLE_TTL_SECONDS`=60. Override: `auth/guest` 10/60s (env `THROTTLE_GUEST_LIMIT`), `auth/google` & `auth/google/preview` & `auth/refresh` 20/60s, `voice/segments` 40/60s, `ai/parse-gift` 40/60s, `ai/read-envelope` 20/60s; `/health/*` bỏ qua. Vượt -> 429 `rate_limited`.
- **Quota AI** (`QuotasService.reserve`, áp cho voice/segments, parse-gift, read-envelope): trừ nguyên tử theo **ngày** và theo gói (BR-47: Free 15 voice + 5 ảnh, Basic 30 + 10, Pro voice không giới hạn + 30 ảnh) -> hết: 429 `quota_exceeded`; Free quá 20 ngày dùng thử -> 403 `trial_expired` (cả thêm phong bì lẫn AI); trần AI toàn hệ thống/ngày `AI_GLOBAL_DAILY_LIMIT`=3000 (0=tắt) -> 429 `ai_capacity` (hoàn lại lượt user). Lỗi nhà cung cấp AI -> hoàn lượt (`release`) + 502 `provider_error`. Guest mới/IP/ngày `NEW_GUESTS_PER_IP_PER_DAY`=20 (RAM, 1 instance) -> 429 `too_many_new_accounts`.
- **Hình dạng lỗi**: `{code, message, request_id, details?}`; mapping mặc định theo status: 400 validation_error, 401 unauthorized, 403 forbidden, 404 not_found, 409 conflict, 413 payload_too_large, 415 unsupported_media_type, 422 unprocessable, 429 rate_limited, 502 provider_error, 503 unavailable; 5xx khác -> `internal_error` "Lỗi máy chủ". `AppError` ghi đè `code` cụ thể. Header phản hồi `x-request-id` (lấy từ `x-correlation-id` nếu khớp `^[A-Za-z0-9-]{8,64}$`).
- **Timestamps** trong response: ISO-8601 UTC; trường tên snake_case. Danh sách: `{items:[...]}` (gifts thêm `next_cursor`).

### 3.2 Auth & hệ thống
| Route | Auth/guard | Request | Response 2xx | Lỗi |
|---|---|---|---|---|
| `POST /v1/auth/guest` (200) | AppCheck; 10/min | `{device_id: string, /^[A-Za-z0-9-]{16,64}$/}` | `{access_token, refresh_token, token_type:'Bearer', expires_in}` | 400, 401 app_check_failed, 429 rate_limited / too_many_new_accounts |
| `POST /v1/auth/google` (200) | AppCheck; 20/min; Authorization (guest) tuỳ chọn | `{id_token: string 100..4000, merge?: boolean (mặc định true)}` | TokenPair + `display_name` | 400, 401 (id_token sai, từ GoogleTokenVerifier), 429 |
| `POST /v1/auth/google/preview` (200) | AppCheck; 20/min; Authorization (guest) tuỳ chọn | `{id_token}` | `{account_exists, email, display_name, account:{events,gifts,plan_items,plan_guests,invitations}\|null, guest:{...}\|null, account_has_data, guest_has_data}` (không tạo/gộp) | như trên |
| `POST /v1/auth/refresh` (200) | 20/min | `{refresh_token: string 20..200}` | TokenPair (xoay vòng: token cũ bị thu hồi) | 401 `unauthorized` (không có/hết hạn), 401 `token_reuse` (dùng lại -> thu hồi toàn bộ token của user) |
| `GET /v1/me` | JWT | - | `{id, display_name, plan, plan_expires_at, trial_ends_at, trial_expired, quota:{period, limit, used}, limits:{max_gifts, ai_photo:{limit,used}, ai_voice:{limit,used}}}` (limit -1 = không giới hạn) | 401 |
| `GET /health/live`, `GET /health/ready` | none, không throttle | - | `{status:'ok'}` | 503 `not_ready` (DB lỗi) |
Swagger `/docs` + `/docs/openapi.json` chỉ khi `DOCS_ENABLED` (mặc định bật ngoài production).

### 3.3 Events (`JwtAuthGuard` cả controller; throttle mặc định)
Hình dạng Event response: `{id, name, type, event_date, location, status, budget_vnd, created_at, updated_at, deleted_at}`.
| Route | Request | Response | Ghi chú/lỗi |
|---|---|---|---|
| `GET /v1/events?include_deleted=true\|false` | query `include_deleted` (chuỗi `'true'`) | `{items:[Event]}` sắp theo event_date DESC, created_at DESC | |
| `POST /v1/events` (201) | `{id?: UUID, name 1..200, type? in EVENT_TYPES, event_date /^\d{4}-\d{2}-\d{2}$/, location? <=300\|null, status? active\|closed, budget_vnd? int 0..2e9\|null}` | Event | Idempotent theo `id` (đã tồn tại của mình -> trả bản cũ); id của owner khác -> 404 |
| `GET /v1/events/:id` | - | Event | 404 `not_found` (không có/đã xoá/không phải của mình) |
| `PUT /v1/events/:id` | như POST + `updated_at?: ISO8601` | Event | Upsert LWW (xem 2.1); bản xoá mềm được hồi sinh |
| `PATCH /v1/events/:id` | các trường của POST (tất cả tuỳ chọn, không có `id`) | Event | 404 |
| `DELETE /v1/events/:id` (204) | - | rỗng | soft delete, idempotent; 404 nếu không thuộc owner |
| `GET /v1/events/:id/stats` | - | `{event_id, confirmed:{total_vnd,count,guests}, pending:{total_vnd,count}, by_side:[{side,count,total_vnd}], by_relationship:[{label\|null,count,total_vnd}]}` | 404 |

### 3.4 Gifts (tiền mừng nhận)
Gift response: `{id, event_id, guest_name, relationship_label, amount_vnd, note, status, source, side, transcript, created_at, updated_at, deleted_at}`.
| Route | Request | Response | Ghi chú/lỗi |
|---|---|---|---|
| `GET /v1/events/:eventId/gifts` | query: `limit` int 1..200 (mặc định 50), `cursor` (base64url `{t,i}`, <=200), `q` <=100 (tìm không dấu trên search_key), `status` confirmed\|pending_review, `relationship` <=100 (rỗng = null), `include_deleted` 'true'\|'false', `side` mine\|parents | `{items:[Gift], next_cursor:string\|null}` sắp theo created_at ASC, id ASC (keyset) | 400 `invalid_cursor`, 404 event |
| `POST /v1/events/:eventId/gifts` (201) | `{client_request_id: UUID, guest_name <=200, amount_vnd int 1..2e9, relationship_label? <=100\|null, note? <=1000\|null, side? mine\|parents}` | Gift (`status=confirmed`, `source=manual`, id = client_request_id) | Idempotent; 409 `event_closed`; 400 `amount_out_of_range`/`name_required`; 404 event |
| `GET /v1/gifts/:id` | - | Gift | 404 |
| `PUT /v1/gifts/:id` | `{event_id: UUID, guest_name <=200, amount_vnd int 0..2e9, relationship_label?, note?, status: confirmed\|pending_review, source? voice\|manual, side?, transcript? <=1000\|null, created_at?, updated_at? ISO8601}` | Gift | Upsert LWW; event phải thuộc owner (kể cả đã xoá) -> 404; 400 `amount_invalid`/`name_required`/`amount_out_of_range`; KHÔNG kiểm `event_closed`; transcript bị bỏ nếu `STORE_TRANSCRIPT=false`; `source` không cập nhật khi gift đã tồn tại |
| `PATCH /v1/gifts/:id` | `{guest_name?, amount_vnd? 0..2e9, relationship_label?, note?, status?, side?}` | Gift | cùng validation nghiệp vụ |
| `POST /v1/gifts/:id/confirm` (200) | `{guest_name?, amount_vnd? 1..2e9, relationship_label?}` | Gift (status=confirmed) | Idempotent nếu đã confirmed và không có sửa |
| `DELETE /v1/gifts/:id` (204) | - | rỗng | soft delete idempotent; 404 |

### 3.5 AI / Voice (cần JWT + AppCheck + quota)
| Route | Request | Response | Lỗi/ghi chú |
|---|---|---|---|
| `POST /v1/ai/parse-gift` (200; 40/min) | `{event_id: UUID, request_id: UUID, text: string 2..500}` | `{request_id, transcript, data:{guest_name\|null, relationship\|null, amount\|null, currency:'VND'}, needs_review, possible_duplicate, warnings:string[], duplicate_candidates:[{gift_id, guest_name, amount}]}` | KHÔNG tạo gift. Idempotent theo (owner, request_id): trả lại `response_json` cũ, không gọi AI/không trừ quota. 400 `text_empty` (<2 ký tự chữ/số); 404 event; 409 `event_closed`; 409 `processing` (job đang xử lý <60s); 429 quota_exceeded/ai_capacity/rate_limited; 502 provider_error (job bị xoá để thử lại) |
| `POST /v1/ai/read-envelope` (200; 20/min; body tối đa 4mb) | `{image_base64: string NN (base64 thuần; tiền tố `data:` bị bỏ), mime?: image/jpeg\|image/png (mặc định jpeg), locale?: 'vi'}`; ảnh giải mã <= `MAX_ENVELOPE_IMAGE_BYTES`=2.621.440 | `{names:[{name, confidence 0..1}] (<=3, đã làm sạch/loại trùng), best_name\|null, relationship_guess\|null, has_amount_text: boolean}` | Chỉ đọc TÊN, không trả số tiền, không lưu ảnh. 400 `image_empty`/`image_invalid`; 413 `image_too_large`; 429 quota_exceeded/ai_capacity; 502 provider_error. Output model sai định dạng -> kết quả rỗng (không lỗi). Cùng quota với parse-gift |
| `POST /v1/voice/segments` (200; 40/min; multipart) | form: `audio` (file; magic bytes m4a/wav/ogg/webm/mp3, <= `MAX_AUDIO_BYTES`=3MB), `event_id` UUID, `request_id` UUID, `duration_ms` int 300..120000 (và <= `MAX_AUDIO_SECONDS`=30s), `side?` mine\|parents, `transcript_hint?` <=300 (chỉ mock), `transcript_text?` <=500 (có thì bỏ qua audio/STT) | `{request_id, job_id, state: confirmed\|pending_review\|failed, transcript, candidate:{guest_name, relationship_label, amount_vnd}, warnings, duplicate_candidates:[{gift_id, guest_name, amount_vnd}]}` | TẠO gift (id = request_id, source=voice, status=state) nếu state != failed. 400 `audio_required`/`audio_too_long`; 413; 415; 404/409 như trên; idempotent theo request_id |
| `GET /v1/voice/jobs/:id` | - | response đầy đủ đã lưu, hoặc `{request_id, job_id, state}` nếu chưa xong | 404 `not_found`; chỉ JWT (không AppCheck) |
Provider: `AI_PROVIDER=mock\|openai` (openai cần `OPENAI_API_KEY`, `STT_MODEL`, `LLM_MODEL`; ảnh dùng `AI_VISION_MODEL` hoặc LLM_MODEL); `AI_TIMEOUT_MS`=25000, `AI_MAX_RETRIES`=1.
Quy tắc state (voice): `failed` nếu no_content hoặc (không tên và amount=0); `pending_review` nếu needs_review/nghi trùng/thiếu tên/amount<=0; ngược lại `confirmed`. Warnings bao gồm mã như `possible_duplicate`, `no_content` (mã khác do `rule-extraction.ts`).

### 3.6 Plan (kế hoạch trước lễ, JWT)
PlanItem: `{id, event_id, category, name, planned_vnd, paid_vnd, status, vendor, due_date, note, created_at, updated_at, deleted_at}`. PlanGuest: `{id, event_id, name, relationship, side, party_size, invite_status, phone, note, created_at, updated_at, deleted_at}`.
| Route | Request | Response | Ghi chú |
|---|---|---|---|
| `GET /v1/events/:eventId/plan/summary` | - | `{event_id, budget_vnd, planned_vnd, paid_vnd, remaining_to_pay_vnd, budget_left_vnd\|null, over_budget, by_category:[{category,planned_vnd,paid_vnd,count}], guests:{count, headcount, headcount_expected, by_status:{planned,invited,confirmed,declined}, by_side:{mine,parents}}}` | 404 event (đã xoá cũng 404) |
| `GET /v1/events/:eventId/plan/items?include_deleted=true` | | `{items:[PlanItem]}` sắp category ASC, created_at ASC | |
| `PUT /v1/plan/items/:id` | `{event_id: UUID, category in PLAN_CATEGORIES, name 1..200, planned_vnd int 0..2e9, paid_vnd? int 0..2e9, status? planned\|deposit\|paid, vendor? <=200, due_date? YYYY-MM-DD, note? <=1000, created_at?, updated_at?}` | PlanItem | Upsert LWW; nếu không gửi `status` -> tự suy từ paid/planned (0=planned, >=planned=paid, còn lại deposit) |
| `DELETE /v1/plan/items/:id` (204) | | | soft delete; 404 |
| `GET /v1/events/:eventId/plan/guests?include_deleted=true` | | `{items:[PlanGuest]}` | |
| `PUT /v1/plan/guests/:id` | `{event_id, name 1..200, relationship? <=100, side? mine\|parents, party_size? int 1..50, invite_status? planned\|invited\|confirmed\|declined, phone? <=30, note? <=1000, created_at?, updated_at?}` | PlanGuest | 400 `name_required` (tên chỉ khoảng trắng) |
| `DELETE /v1/plan/guests/:id` (204) | | | |

### 3.7 Invitations - lịch đi mừng (JWT)
Invitation response: `{id, person_name, relationship, occasion, event_date, event_time, location, planned_vnd, given_vnd, status, note, created_at, updated_at, deleted_at}`.
| Route | Request | Response |
|---|---|---|
| `GET /v1/invitations?include_deleted=true` | | `{items:[Invitation]}` |
| `PUT /v1/invitations/:id` | `{person_name 1..200, relationship? <=100, occasion? in OCCASIONS, event_date YYYY-MM-DD, event_time? /^([01]\d\|2[0-3]):[0-5]\d$/\|null, location? <=300, planned_vnd? int 0..2e9, given_vnd? int 0..2e9, status? upcoming\|attended\|skipped, note? <=1000, created_at?, updated_at?}` | Invitation (upsert LWW; id owner khác -> 404) |
| `DELETE /v1/invitations/:id` (204) | | soft delete; 404 |

### 3.8 Export (JWT; throttle mặc định)
| Route | Request | Response | Lỗi |
|---|---|---|---|
| `POST /v1/events/:id/exports` (201) | `{columns?: subset of [guest,amount,relationship,note,status,created_at,side] (mặc định guest,amount,relationship), include_pending?: boolean (mặc định false; thêm cột status), from?: ISO8601, to?: ISO8601}` (lọc theo gifts.created_at) | `{id, file_name, rows, confirmed_total_vnd, expires_at, download_url:'/v1/exports/<id>'}` | 404 event |
| `GET /v1/exports/:id` | - | file `.xlsx` (res.download) | 404; 410 `export_expired` (TTL `EXPORT_TTL_MINUTES`=30 hoặc file mất). Ô văn bản qua `excelSafe` (chống CSV/formula injection) |

---------------------------------------------------------------------------
## 4. Mobile client API surface (`ApiClient`)

Base URL: `ApiClient.baseUrl` = pref `serverUrl` hoặc `--dart-define=API_BASE_URL` (mặc định `http://10.0.2.2:3000`). Timeout `AppConfig.apiTimeout`=20s (`voiceTimeout`=45s khai báo nhưng không dùng trong ApiClient vì không còn upload audio).
Header mọi request: `content-type/accept: application/json`, `x-correlation-id` (uuid v4), `x-firebase-appcheck` (nếu có token), `authorization: Bearer` (khi authed).

| Method Dart | HTTP | Dùng ở |
|---|---|---|
| `ping()` | `GET /health/live` (6s) | kiểm tra máy chủ |
| `me()` | `GET /v1/me` | Cài đặt |
| (nội bộ `_doReauth`) | `POST /v1/auth/refresh` -> nếu lỗi `POST /v1/auth/guest {device_id}` | tự động |
| `loginGoogle(idToken, merge)` | `POST /v1/auth/google {id_token, merge}` | lưu token mới, trả `display_name` |
| `previewGoogle(idToken)` | `POST /v1/auth/google/preview {id_token}` | hộp thoại đồng bộ |
| `putEvent/deleteEvent` | `PUT/DELETE /v1/events/:id` | SyncService |
| `putGift/deleteGift` | `PUT/DELETE /v1/gifts/:id` | SyncService |
| `putPlanItem/deletePlanItem` | `PUT/DELETE /v1/plan/items/:id` | SyncService |
| `putPlanGuest/deletePlanGuest` | `PUT/DELETE /v1/plan/guests/:id` | SyncService |
| `putInvitation/deleteInvitation` | `PUT/DELETE /v1/invitations/:id` | SyncService |
| `listEvents` | `GET /v1/events` | restore |
| `listGifts(eventId,cursor,limit=200)` | `GET /v1/events/:id/gifts?limit&include_deleted=true&cursor` | restore |
| `listPlanItems/listPlanGuests(eventId)` | `GET /v1/events/:id/plan/items`, `.../plan/guests` | restore |
| `listInvitations` | `GET /v1/invitations` | restore |
| `parseGift(eventId, requestId, text)` | `POST /v1/ai/parse-gift` -> `ParsedGift.fromJson` (đọc `data.guest_name`, `data.relationship`, `data.amount`, `needs_review`, `possible_duplicate`, `warnings`; thiếu `needs_review` coi là true) | RecordingController (STT trên máy) |
| `readEnvelope(imageBase64, mime='image/jpeg')` | `POST /v1/ai/read-envelope {image_base64, mime, locale:'vi'}` -> `EnvelopeAiResult.fromJson` (names, best_name, relationship_guess, has_amount_text) | EnvelopeAiService; ảnh đã resize 1280px, JPEG q82 |

**Backend routes mobile KHÔNG gọi**: `POST /v1/events`, `PATCH /v1/events/:id`, `GET /v1/events/:id`, `GET /v1/events/:id/stats`, `POST/GET/PATCH/POST confirm /v1/gifts*` (create/get/patch/confirm), `POST /v1/voice/segments`, `GET /v1/voice/jobs/:id`, `GET .../plan/summary`, export (`POST /v1/events/:id/exports`, `GET /v1/exports/:id`). Thống kê/xuất Excel/plan-summary tính/xuất ở client.

**Xử lý lỗi (`_send`/`_decode`)**
- Trả `Map` JSON nếu 2xx (body rỗng/204 -> `{}`). Ngoài 2xx -> `ApiException(status, code, message, requestId)`; `code` mặc định `http_<status>`, `message` mặc định "Request failed". `isQuota` = status 429 **hoặc** code `quota_exceeded`; `isAuth` = status 401.
- 401 trên request có auth và chưa retry -> `_reauth()` (single-flight `_authFlight`: refresh, thất bại thì guest mới) rồi gửi lại 1 lần; vẫn 401 -> `ApiException`.
- `NetworkException`: SocketException, TimeoutException (`'timeout'`), `http.ClientException`. An toàn để thử lại.
- Tiêu thụ: SyncService (mô tả ở 2.1); RecordingController: Network -> gift `failed` + banner `err_network`; ApiException `isQuota` -> banner `err_quota`, khác -> `failed` với `e.message`; EnvelopeScanController: 429 -> `scan_err_quota`, ApiException khác -> `scan_err_ai`, Network -> `scan_err_offline`, đều dùng fallback OCR trên máy.
- Token: access/refresh trong `FlutterSecureStorage`; `setBaseUrl` xoá token.

---------------------------------------------------------------------------
## 5. Điểm không nhất quán / rủi ro hợp đồng (đã xác minh trong code)
1. `isQuota` coi MỌI 429 là hết quota (kể cả `rate_limited`, `ai_capacity`, `too_many_new_accounts`) -> thông điệp "hết lượt" sai ngữ cảnh; mobile nên phân biệt theo `code`.
2. Mobile không dùng `/v1/voice/segments`, `POST /v1/events`, `PATCH`, `confirm`, stats, export, plan summary (backend còn hỗ trợ; các route này là dư với client hiện tại). `voiceTimeout` còn khai báo nhưng không dùng.
3. App Check: mobile gắn `x-firebase-appcheck` mọi request, nhưng khi `enforce` và không có token, 401 `app_check_failed` ở route AI/guest khiến `_send` tưởng token hết hạn -> `_reauth()` + gửi lại thừa 1 lần trước khi báo lỗi (không phân biệt code `app_check_failed` với `unauthorized`).
4. Restore không đối xứng: gifts lấy `include_deleted=true` (khôi phục tombstone), nhưng events/plan items/plan guests/invitations không kèm `include_deleted`; xoá mềm event không cascade con.
5. Outbox: LWW dựa trên đồng hồ client; DELETE dùng đồng hồ server (`updated_at=now`) nên một PUT muộn có `updated_at` cũ hơn sẽ không hồi sinh bản đã xoá. Gift `PUT` không kiểm `event_closed` (khác `POST` create), bản ghi lỗi 4xx vĩnh viễn (vd 404 do event không thuộc owner, 400 `name_required`) bị thử lại tối đa 6 lần rồi nằm im trong outbox tới khi "Đồng bộ ngay" (`resetAttempts`).

## F-17 - Đa tiền tệ / giọng nói theo ngôn ngữ (bổ sung)
- Bảng `events`, `invitations`: cột `currency varchar(3) NOT NULL DEFAULT 'VND'` (migration `1730000000006-add-currency`; sqlite app schema v5). API sự kiện/lời mời nhận và trả `currency`.
- `POST /v1/ai/parse-gift` và `POST /v1/voice/segments`: thêm trường tuỳ chọn `locale` (BCP-47, mặc định vi). Phản hồi `parse-gift` `data.currency` = tiền của sự kiện. Cảnh báo mới: `currency_mismatch` (không có tỷ giá), `currency_converted` (F-17b). Khi đã quy đổi, `data.fx` = {from,to,original_amount,rate,as_of,source: live|cache|static}; `voice/segments` trả `candidate.fx`. Cấu hình: `FX_API_URL`.
- Kiểm tra số tiền khi tạo/sửa quà dùng trần theo tiền của sự kiện.
