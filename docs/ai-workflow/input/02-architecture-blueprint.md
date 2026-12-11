# 02 - Architecture Blueprint (Gift Voice)

Phạm vi: app Flutter `mobile/` (package `gift_flow`, applicationId `com.asc.gift_flow`), backend NestJS `backend/`, và phần dùng chung với `D:\App_Start_Up\music_asc\muvik`.
Mọi khẳng định bên dưới đã đối chiếu với mã nguồn tại thời điểm viết (working tree có nhiều thay đổi chưa commit - xem mục 9). Tham chiếu dạng `file:dòng`, đường dẫn tính từ `mobile/lib/` (Flutter) hoặc `backend/src/` (NestJS) trừ khi ghi khác.

---

## 1. Bức tranh tổng thể

- Local-first: dữ liệu ghi SQLite (sqflite) trước, đẩy lên backend qua **outbox** khi có mạng. App dùng được offline (nhập tay, xem cache); AI cần mạng.
- Giọng nói: nhận dạng **trên máy** (plugin `speech_to_text`, locale vi) -> chỉ gửi **văn bản** lên `POST /v1/ai/parse-gift` (không gửi audio). Endpoint audio `POST /v1/voice/segments` vẫn còn ở backend nhưng app hiện không gọi (xem mục 9).
- Phong bì: ảnh (camera/thư viện) -> thu nhỏ trên máy -> `POST /v1/ai/read-envelope` -> backend gọi model vision, **chỉ trả tên** -> người dùng tự nhập tiền.
- Auth: guest theo `device_id` (UUID) -> JWT access 15 phút + refresh xoay vòng; tuỳ chọn đăng nhập Google và gộp dữ liệu guest.
- Chống lạm dụng: Firebase App Check (header `X-Firebase-AppCheck`), quota AI theo người dùng, trần AI toàn hệ thống/ngày, giới hạn tài khoản guest mới theo IP, throttler + nginx.

```mermaid
flowchart LR
  subgraph Mobile["Flutter app (mobile/lib)"]
    P["presentation/ (screen_*, dialogs, common_components)"]
    C["controller/ (GetxController)"]
    S["services/application (api_client, sync, notification, surface_updater, speech_logic, envelope_*)"]
    R["repository/ (event, gift, plan, invitation, outbox)"]
    DB[("services/storage: SQLite + PrefStore + SecureStorage")]
    P --> C --> S
    C --> R
    S --> R --> DB
    S --> DB
  end
  subgraph Native["Android native"]
    W["Home widgets x6 (Kotlin, home_widget)"]
    N["Ongoing + reminder notifications (flutter_local_notifications)"]
  end
  subgraph Backend["NestJS backend (backend/src)"]
    G["Guards: JwtAuthGuard, AppCheckGuard, ThrottlerGuard"]
    M["Modules: auth, events, gifts, plan, invitations, ai-parse, voice, statistics, export, quotas, audit, health"]
    AI["ai: AiService + STT/LLM/Vision providers (mock | openai)"]
    D[("PostgreSQL prod / sql.js dev")]
    G --> M --> D
    M --> AI
  end
  S -- "HTTPS JSON: Bearer JWT + X-Firebase-AppCheck + x-correlation-id" --> G
  S -.-> W
  S -.-> N
  AI -- "API key chi o env backend" --> OAI["OpenAI-compatible API"]
```

---

## 2. Flutter app - kiến trúc phân lớp

### 2.1 Quy tắc lớp (`mobile/CLAUDE.md`)

`presentation/` -> `controller/` -> `services/` -> `repository/` -> `services/storage/`.
Thực tế trong code (cần biết khi review):
- Controller gọi **trực tiếp repository** (ví dụ `GiftController(gifts, eventC, sync)` giữ `GiftRepository`, `main.dart:96`) chứ không chỉ qua service. Lớp "services" ở đây là dịch vụ ứng dụng (API, sync, thông báo...) chứ không phải tầng nghiệp vụ bắt buộc.
- Logic thuần để test được được tách khỏi plugin: `services/application/speech_logic.dart` (TurnBuffer/TurnPolicy/voiceHint), `models/data_models/parsed_gift.dart` (`decideSave`), `models/data_models/notif_prefs.dart` (`QuietHours`), `NotificationService.planAll` (static, thuần).
- Chuỗi chữ: XML `lib/xml_strings/values*/strings.xml`, dùng `'key'.tr`; cờ build qua `AppFigs` (`configs/app_figs.dart`), **không** đọc `appFlavor` trực tiếp.

### 2.2 Cấu trúc thư mục `mobile/lib`

| Thư mục | Nội dung chính |
|---|---|
| `configs/` | `app_config.dart` (hằng số: `maxAmountVnd`, `duplicateWindow`, `apiBaseUrl`...), `app_figs.dart` (flavor), `locale_config.dart` (`AppLocaleConfig`, 16 locale), `pref_const.dart` (key prefs), `pref_defaults.dart` |
| `controller/` | `event_controller`, `gift_controller`, `gift_list_controller`, `recording_controller` (635 dòng, lớn nhất), `plan_controller`, `invitation_controller`, `settings_controller`, `language_controller`, `envelope_scan_controller` |
| `models/data_models` | `gift_event`, `gift_record`, `invitation`, `plan_models`, `parsed_gift`, `notif_prefs`; `models/ui_models/gift_status.dart` |
| `presentation/` | `screen_shell` (khung 4 tab + `FloatingMicNav`), `screen_home`, `screen_events`, `screen_gifts`, `screen_recording`, `screen_scan` (camera, picker, confirm), `screen_plan`, `screen_invitations`, `screen_statistics`, `screen_export`, `screens_settings`, `screens_onboarding`, `screens_iap`, `screen_splash`, `dialogs/rate_app_dialog.dart`, `common_components/` |
| `repository/` | `event_`, `gift_`, `plan_`, `invitation_repository`, `outbox_repository`, `gift_filter` |
| `services/application` | `api_client`, `sync_service`, `app_check_service`, `google_auth_service`, `notification_service`, `surface_updater`, `envelope_ai_service`, `envelope_scanner` (ML Kit dự phòng), `speech_logic`, `export_service`, `feedback_service`, `theme_service`, `app_lifecycle_service` |
| `services/storage` | `database_helper`, `schema` (version 4: events, gifts, outbox, plan_items, plan_guests, invitations - `schema.dart:5`), `pref_store` |
| `tour/` | `tour_anchor`, `tour_controller`, `tour_overlay`, `tour_steps` |
| `utils/` | `app_localize`, `app_log`, `date_fmt`, `money`, `text_utils`, `toast_utils` |
| `values/` | `app_assets`, `app_colors`, `app_pages` (GetPage), `app_theme`, `route_name` |
| `xml_strings/` | 16 thư mục `values`, `values-vi`, `values-ko`, `values-ja`, `values-zh-rCN`, `values-zh-rTW`, `values-id`, `values-fr`, `values-de`, `values-es`, `values-pt`, `values-it`, `values-ru`, `values-tr`, `values-ar`, `values-fa`; mỗi thư mục 822 `<string>` |

### 2.3 Chuỗi khởi động (`main.dart:43-115`)

```mermaid
sequenceDiagram
  participant M as main()
  participant Z as runZonedGuarded
  M->>Z: ensureInitialized, portraitUp, status bar
  Z->>Z: PrefStore.init()
  Z->>Z: initializeDateFormatting()
  Z->>Z: AppLocalize.ensureConfigured + loadTranslations (AscLocale, 16 locale)
  Z->>Z: hide navigation bar (SystemUiMode.manual, chi overlay top)
  Z->>Z: ApiClient.loadBaseUrl() (prefs server_url > dart-define API_BASE_URL)
  Z->>Z: _setupDependencies()
  Note over Z: AppCheckService.init (Firebase+App Check, khong chan neu loi)
  Note over Z: Get.put permanent: AppLifecycleService, TourController, ApiClient,<br/>EnvelopeScanController(EnvelopeAiService), OutboxRepository,<br/>Event/Gift/Plan/InvitationRepository, SettingsController.init, ThemeService.apply,<br/>SyncService.init, EventController, GiftController, RecordingController,<br/>GiftListController, PlanController, NotificationService.init,<br/>InvitationController, SurfaceUpdater, GoogleAuthService, ShellController
  Z->>Z: runApp(GiftFlowApp) -> GetMaterialApp initialRoute /splash
  Z-->>M: loi khong bat -> AscLogger.error('Uncaught error')
```

- Tất cả controller/service **permanent** (`Get.put(..., permanent: true)`) - sống suốt vòng đời app; thứ tự đăng ký có phụ thuộc (repository -> SettingsController -> SyncService -> EventController -> GiftController -> ... -> SurfaceUpdater).
- `AppLifecycleService` (`services/application/app_lifecycle_service.dart`) là observer vòng đời duy nhất; đăng ký qua `addResumedListener/addBackgroundListener/addMetricsListener/addBrightnessListener`. Ví dụ `_bindSystemUi` (`main.dart:161-167`) ẩn lại thanh điều hướng khi resume và đổi theme khi độ sáng hệ thống đổi.
- **Splash** (`screen_splash/splash_screen.dart:25-47`): `EventController.load()`, kick `SyncService.sync()` (không chặn), tối thiểu 1,4 giây, rồi rẽ nhánh: chưa chọn ngôn ngữ & chưa onboarding -> `/language`; chưa onboarding -> `/onboarding`; chưa có sự kiện -> `/event-edit {first:true}`; còn lại -> `/shell`.
- **Shell** (`screen_shell/shell_screen.dart`): `IndexedStack` 4 tab (Home 0, Events 1, Gifts 2, Settings 3) + `FloatingMicNav`; màn ghi âm và quét là route riêng, **không có navbar** (`app_pages.dart`, `fullscreenDialog: true` cho `/recording`).
- Routes (`values/route_name.dart`, `values/app_pages.dart`): `/splash /onboarding /shell /recording /record-result /gift-edit /event-edit /event-detail /plan /invitations /scan /scan/gallery /scan/confirm /statistics /export /language /premium /settings/{widgets,notifications,notifications/sound,notifications/quiet,privacy,terms,profile,recording,backup,about}`. Không có route analytics (xem mục 7).
- Theme (`values/app_theme.dart`, `values/app_colors.dart`, `services/application/theme_service.dart`): `ThemeService.apply` đặt cờ tĩnh `AppColors.dark` theo `ThemeModeKey` (light/dark/system), `ThemeService.change` gọi `Get.forceAppUpdate()` để dựng lại cây widget. `GetMaterialApp` cố định `themeMode: ThemeMode.light` (`main.dart:125`) - dark mode thực chất do bảng màu tĩnh, không phải `ThemeData.dark`.
- Text scale được kẹp 0,9-1,3 (`main.dart:140-144`), khoá dọc (`main.dart:47`).

### 2.4 Bản địa hoá

- `AppLocaleConfig` (`configs/locale_config.dart`) cấu hình `AscLocale` với 16 locale (`en_US` làm fallback) và hai pref key `language`, `follow_system_language`.
- `AppLocalize.ensureConfigured` (`utils/app_localize.dart:17-26`): lựa chọn đã lưu -> ngôn ngữ máy (`resolve`, khớp language+country rồi language) -> `en_US`. `main.dart:127-128` dùng `AscLocale.getAppLocale()`, `fallbackLocale`, `supportedLocales`.
- `pubspec.yaml:93-114` khai báo đủ 16 thư mục XML làm asset. `tool/check_strings.py` chỉ kiểm key dùng trong code có mặt ở `values` và `values-vi` (không kiểm 14 locale còn lại).
- Hiện trạng dịch: theo `mobile/CLAUDE.md`, ko/ja/zh-CN/zh-TW/id đã dịch, các locale còn lại là **bản sao tiếng Anh** (822 khoá/locale, số khoá khớp nhau). Màn `LanguageScreen` dùng ở lần đầu và trong Cài đặt (`language_controller.dart`, route `/language` có `BindingsBuilder` truyền `fromSettings`).
- Lưu ý: prompt AI, thông điệp lỗi backend và `locale: 'vi'` gửi khi đọc phong bì (`api_client.dart:~304`) đều là tiếng Việt cố định; AI chỉ hỗ trợ tiếng Việt (`ReadEnvelopeDto.locale` chỉ nhận `'vi'`).

### 2.5 Thông báo, widget, surface updater

- `NotificationService` (`services/application/notification_service.dart`, Android only):
  - Thông báo ongoing "trạng thái" (id 1001, kênh `giftflow_status`, `ongoing: true`) thu gọn/mở rộng hiện tổng tiền, chi tiết; "có tiền mừng mới" (id 1002).
  - Nhắc lịch: `scheduleAll` huỷ mọi pending id >= 100000 rồi lập lại theo `planAll` (`:347-366`), dùng `inexactAllowWhileIdle`. Dải id: lời mời 100000+, sự kiện 20000000+, công việc 40000000+, phong bì 60000001, báo cáo tuần 60000002 (`:89-95`).
  - Kênh Android bất biến nên mỗi tổ hợp (âm, rung) một kênh; 6 âm tuỳ chọn (`NotifSound`, file `res/raw/snd_<id>.wav`), phát thử qua `MethodChannel('giftflow/sound')`.
- `SurfaceUpdater` (`services/application/surface_updater.dart`): gom thay đổi từ `GiftController.stats/todayVnd`, `EventController.active/events`, `InvitationController.stats`, cờ `statusNotification` bằng debounce 1 giây, rồi (1) lập lại nhắc, (2) cập nhật thông báo ongoing, (3) ghi dữ liệu qua `HomeWidget.saveWidgetData` và `HomeWidget.updateWidget` cho 6 provider Kotlin (`Countdown/Tasks/Stats x Small/Medium` trong `android/.../widget/`, `WidgetBinder.kt`); `pinWidget` yêu cầu ghim widget.
- Tiêu đề/nhắc dùng `SurfaceSnapshot` chung (tổng tiền, phong bì, khách, chờ duyệt, hôm nay, top khách, sự kiện/lời mời sắp tới, công việc hôm nay, đã chi kế hoạch).

### 2.6 Luồng quét phong bì / camera

`/scan` (`ScanCameraScreen`, plugin `camera`, ResolutionPreset.high) hoặc `/scan/gallery` (`EnvelopePickerScreen`, `photo_manager`) -> `EnvelopeScanController.useImage` -> `EnvelopeAiService.prepare` (xoay/lật, tối đa 1280 px cạnh dài, JPEG q82, chạy trong `compute`) -> `ApiClient.readEnvelope` -> `/scan/confirm` (`EnvelopeConfirmScreen`) -> `GiftController.addManual` (có tiền) hoặc `addNameOnly` (chỉ tên, trạng thái `pending_review`, amount 0). Khi API lỗi/offline/429: hiện mã lỗi (`scan_err_quota|scan_err_ai|scan_err_offline`) và dự phòng ML Kit (`EnvelopeScanner.recognizePath`) chỉ gợi ý tối đa 3 dòng làm tên. Phase UI: `idle, detect, read, extract, confirm`.

### 2.7 Tour lần đầu, đánh giá app, IAP demo

- Tour (`lib/tour/`): `TourAnchor` bọc widget; bước khai báo ở `tour_steps.dart` (`TourAnchors`: `home_event, act_voice, act_manual, act_scan, act_gallery, nav_mic, events_overview, events_create, gifts_search, gifts_menu, settings_premium, settings_notif, settings_language`); `TourController` theo **từng tab** (`tour_seen_tab_<i>` trong `PrefStore`), chỉ chạy khi mở tab; `TourOverlay` bọc `child` của `GetMaterialApp` (`main.dart:146`).
- Đánh giá: `dialogs/rate_app_dialog.dart` (dialog + bottom sheet dùng chung `RateStars`/nội dung) + `FeedbackService` (mở store/email, chỉ ghi "đã mở", không khẳng định "đã đánh giá"); điều kiện ở BR-34/BR-44. Bottom sheet hiện từ `ShellController` khi `TourController.active` tắt sau tour tab 0.
- Sự kiện hiện hành: `EventController.active` là nguồn duy nhất (Trang chủ, tab Danh sách, ghi âm, quét, nhập nhanh). Chọn mặc định bằng hàm thuần `pickDefaultEvent` (`lib/utils/event_pick.dart`); lựa chọn thủ công lưu `PrefConst.activeEventPinned`. `GiftListController(followActive: true)` (tab Danh sách) tự đặt `filter.eventId = active.id`.
- Bàn phím: `main.dart` bọc `MediaQuery` bằng `effectiveViewInsets` (`lib/utils/keyboard_inset.dart`): khi Android đã thu nhỏ cửa sổ (`adjustResize`) mà Flutter vẫn báo `viewInsets.bottom`, phần inset đã bị trừ để Scaffold/bottom sheet không cộng đôi (C-01).
- Quét phong bì (camera): ảnh chụp được cắt theo khung quét (`cropRectForFrame`, `lib/utils/scan_crop.dart`) trước khi vào `EnvelopeScanController.useImage`.
- IAP: `screens_iap/premium_screen.dart` chỉ là **demo** - gói 59.000đ/tháng (đứng trước), 399.000đ/năm, lưu `PrefConst.iapDemoPlan` cục bộ; đầu màn là `iap_video_header.dart` (package `video_player`, asset `assets/videos/bg_iap.mp4`, ảnh tĩnh dự phòng `img_iap_poster.webp`) + `_WavePainter` che viền video; chưa nối Google Play Billing; backend luôn `plan: 'free'`.

### 2.7b Quảng cáo (AdMob) - phân vai gói dùng chung

- `asc_common` = nền kiến trúc/UI (component, localization, prefs, logging, flavor); **không** chứa ads. `dsp_base` = Firebase + AdMob + consent, ghim git `asctechsoft/dsp_base_app` (nhánh `feat/global-ads-flows`, commit `da12f52`; chưa merge `main`). App nào cần ads mới thêm `dsp_base`.
- Lớp dùng chung trong `dsp_base`: `DspGlobalBanner` + `DspBannerHost` (banner chung ngoài Navigator, giữ cây widget cố định), `DspNativeAdCard` (chỉ chiếm chỗ khi đã tải), `DspFullScreenNativeAdScreen` (+ factory Kotlin riêng của app), `DspActionInterstitial` (sau thao tác, trần ngày), `DspAdsConfig.extraHideCondition` (điều kiện ẩn riêng của app).
- Phần riêng Gift Voice: `AppAds` (ad unit, danh sách route, `isPremium`, Remote Config `ads_enabled`, interstitial splash), `FsnNativeAdFactory.kt` + `lout_fsn_native_ad.xml` (đăng ký ở `MainActivity`), `manifestPlaceholders["admobAppId"]` (product dùng `-PADMOB_APP_ID`, flavor khác dùng App ID mẫu của Google).
- Khởi động: `main.dart` → `AppCheckService.init()` rồi `AppAds.init()` (chờ tối đa 6s, không ném lỗi). `firebase_core ^4` / `firebase_app_check ^0.4` để khớp `dsp_base`.

### 2.8 Hạ tầng dữ liệu cục bộ

- `DatabaseHelper`/`Schema` (sqflite): bảng `events`, `gifts`, `outbox`, `plan_items`, `plan_guests`, `invitations`; migration `ALTER TABLE` (thêm `side`, `budget_vnd`, các bảng kế hoạch/lời mời); có test migration v2->v3 (`test/db_migration_test.dart`).
- `PrefStore` (SharedPreferences có kiểu): mọi key ở `PrefConst`, mặc định ở `PrefDefaults`; token nhạy cảm ở `flutter_secure_storage` (`api_client.dart:102-119`); `device_id` ở SharedPreferences thường.
- `OutboxRepository`: mỗi `(entity, id)` tối đa 1 dòng (`ConflictAlgorithm.replace`); `SyncService` đẩy theo thứ tự event trước.

---

## 3. Backend NestJS - bố cục module

`backend/src/app.module.ts` nạp: `ConfigGlobalModule`, `TypeOrmModule` (Postgres prod / sql.js dev), `ThrottlerModule` (+ `APP_GUARD ThrottlerGuard`), rồi các module:

| Module | Vai trò | Endpoint chính |
|---|---|---|
| `auth` | guest, Google (verify + merge + preview), refresh xoay vòng, `/me` | `POST /v1/auth/guest`, `/auth/google`, `/auth/google/preview`, `/auth/refresh`; `GET /v1/me` |
| `app-check` | `AppCheckVerifier` (RS256, JWKS cache 6 giờ) + `AppCheckGuard` (off/monitor/enforce) | - |
| `events` | CRUD + `PUT /:id` upsert idempotent (LWW) | `/v1/events` |
| `gifts` | nhập tay, upsert, patch, confirm, xoá mềm, cursor pagination, duplicate | `/v1/events/:id/gifts`, `/v1/gifts/:id` |
| `plan` | khoản chi + khách dự kiến + tổng hợp | `/v1/events/:id/plan/*`, `/v1/plan/*` |
| `invitations` | lịch đi mừng | `/v1/invitations` |
| `ai` | `AiService` (pipeline), `vn-amount` (bộ đọc số tiền xác định), `envelope` (parse đầu ra vision), providers (STT/LLM/Vision, mock hoặc openai) | - |
| `ai-parse` | `ParseService` (text -> tên/quan hệ/tiền), `EnvelopeService` (ảnh -> tên) | `POST /v1/ai/parse-gift`, `/v1/ai/read-envelope` |
| `voice` | (legacy cho app hiện tại) audio -> STT -> LLM, MIME sniff, tạo gift | `POST /v1/voice/segments`, `GET /v1/voice/jobs/:id` |
| `statistics` | tổng confirmed, pending, theo quan hệ/nhóm | `GET /v1/events/:id/stats` |
| `export` | XLSX, TTL, chống formula injection | `POST /v1/events/:id/exports`, `GET /v1/exports/:id` |
| `quotas` | quota theo người dùng/tháng + trần toàn hệ thống/ngày | - |
| `audit` | audit log đã lọc PII | - |
| `health` | `/health/live`, `/health/ready` (bỏ throttle) | - |

`main.ts` -> `loadConfig()` (fail-fast) -> `configureApp` (`app.setup.ts`): request-id middleware, JSON body 100kb (riêng `/v1/ai/read-envelope` 4MB), helmet, CORS đóng mặc định, `AllExceptionsFilter`, `ValidationPipe({whitelist, forbidNonWhitelisted, transform})`, `trust proxy` khi production. Swagger `/docs` chỉ khi `DOCS_ENABLED` (mặc định `!isProd`).

```mermaid
flowchart TB
  AppModule --> Config["ConfigGlobalModule (CONFIG)"]
  AppModule --> TypeOrm["TypeOrmModule"]
  AppModule --> Throttler["ThrottlerModule (APP_GUARD)"]
  AppModule --> Auth
  AppModule --> Events
  AppModule --> Gifts
  AppModule --> Voice
  AppModule --> Parse["ai-parse"]
  AppModule --> Plan
  AppModule --> Invitations
  AppModule --> Statistics
  AppModule --> Export
  AppModule --> Health
  Auth --> Quotas
  Auth --> GoogleVerifier
  Auth -.-> AppCheck
  Parse --> Ai
  Parse --> Quotas
  Parse --> Gifts
  Parse --> Events
  Voice --> Ai
  Voice --> Quotas
  Voice --> Gifts
  Voice --> Events
  Gifts --> Events
  Gifts --> Audit
  Events --> Audit
  Plan --> Audit
  Invitations --> Audit
  Export --> Events
  Export --> Audit
  Ai --> Providers["STT / Extraction / Vision providers"]
```

(Các mũi tên phản ánh `constructor` của service; `AppCheckGuard` được gắn bằng `@UseGuards` trên controller auth/ai-parse/voice.)

Triển khai: `Dockerfile` (node:20-alpine 2 stage, user không root, `TZ=UTC`, healthcheck `/health/live`), `infra/docker-compose.yml` (postgres 16, api, caddy; `env_file ../.env`, giới hạn RAM 512M), `infra/nginx-giftflow*.conf` (limit_req 300r/m API, 20r/m auth), `infra/scripts/{backup,smoke}.sh`, `scripts/smoke-full.mjs`. Production dùng migration (`migrationsRun: true, synchronize: false`, `database/database.config.ts:28-29`); dev/test sql.js với `synchronize: true`. Có 4 migration.

---

## 4. Hai phía nói chuyện với nhau thế nào

### 4.1 Giao thức (`services/application/api_client.dart`)

- Mọi request: `content-type/accept JSON`, `x-correlation-id` (uuid), `x-firebase-appcheck` (nếu `AppCheckService.token()` có), `authorization: Bearer <access>` (`:172-179`). Timeout `AppConfig.apiTimeout = 20s`; ping `/health/live` 6s.
- Auth: `ensureAuth` -> nếu chưa có token: refresh bằng refresh_token đã lưu; thất bại -> `POST /v1/auth/guest {device_id}`. Gặp 401 thì reauth một lần rồi gửi lại (`:187-196`). Token lưu `flutter_secure_storage`.
- Đổi máy chủ (Cài đặt -> Sao lưu & đồng bộ): `setBaseUrl` xoá token (token thuộc máy chủ khác).
- Lỗi: `ApiException(status, code, message)` với `isQuota` (429/`quota_exceeded`), `isAuth` (401); `NetworkException` cho mạng/timeout. Backend trả lỗi dạng `{code, message, request_id}`.

### 4.2 Sync outbox

1. Mọi ghi local (gift/event/plan/invitation) chạy trong một transaction SQLite: ghi bản ghi `synced=0` + `OutboxRepository.enqueue(entity, id, action)` (`gift_repository.dart:25-37, 95-122`).
2. `SyncService.schedule()` debounce 2 giây rồi `sync()`; nghe `AscConnectivity` để sync khi có mạng lại; timer 30 giây thử lại khi đang "offline" (`sync_service.dart:61-92`).
3. `sync()`: `ensureAuth`, lặp `outbox.pending()` (tối đa 6 lần thất bại/dòng, event ưu tiên trước), `_push` từng dòng bằng **PUT idempotent** (`PUT /v1/events/:id`, `/v1/gifts/:id`, `/v1/plan/items/:id`, `/v1/plan/guests/:id`, `/v1/invitations/:id`) hoặc DELETE (404 được bỏ qua). Lỗi 4xx của một bản ghi chỉ đánh dấu `markFailed`, không chặn bản ghi khác. Bản ghi `processing/failed` không bao giờ được đẩy (`:186-188`).
4. Server áp dụng **last-write-wins theo `updated_at`** do client gửi (`gifts.service.ts:197`, `events.service.ts:82`...); PUT cũng "hồi sinh" bản ghi đã xoá mềm (`deletedAt = null`).
5. Khôi phục: `restoreFromServer` (đăng nhập Google/máy mới) duyệt events -> plan items/guests -> gifts theo cursor -> invitations, upsert theo id (không nhân đôi), tăng `dataVersion` để UI reload.
6. AI không đi qua outbox: `parse-gift` là gọi trực tuyến có `request_id = id bản ghi`; kết quả `_apply` -> `GiftRepository.save` (enqueue) rồi mới đồng bộ như dữ liệu thường.

### 4.3 App Check

- Client (`app_check_service.dart`): chỉ Android; bản product dùng Play Integrity, bản `dev/alpha/claude` (`AppFigs.isShowTestOption`) dùng debug provider với `APPCHECK_DEBUG_TOKEN` (dart-define, không commit); lỗi lấy token -> tạm ngừng thử 5 phút, token timeout 4 giây; không chặn app.
- Server (`app-check.guard.ts`): `APP_CHECK_MODE=off|monitor|enforce` (mặc định **off**, `config.ts:101`); bật guard ở `auth/guest`, `auth/google`, `auth/google/preview`, `ai/parse-gift`, `ai/read-envelope`, `voice/segments`. Verifier tự kiểm RS256/JWKS/iss/aud/exp/sub, không cần Admin SDK. Quy trình bật: xem `backend/docs/SECURITY.md`.

### 4.4 Auth & quyền sở hữu

JWT access HS256 TTL `JWT_ACCESS_TTL_SECONDS=900`, refresh `REFRESH_TTL_DAYS=30` lưu hash SHA-256, xoay vòng, dùng lại token cũ -> thu hồi toàn bộ (`auth.service.ts:157-170`). Mọi query lọc `ownerId`; tài nguyên của người khác trả 404. Google: `loginGoogle` có thể gộp dữ liệu guest (`mergeGuest`, transaction) hoặc `merge=false`; `previewGoogle` chỉ đếm dữ liệu để app hỏi người dùng (`screens_settings/google_sync_dialog.dart`).

---

## 5. Build, flavor, phân phối

- Flavor (Android `productFlavors`, cùng dimension `environment`): `alpha`, `dev`, `product`, `claude`; **cùng applicationId** nên một `google-services.json` dùng chung; `-alpha/-dev/-claude` thêm `versionNameSuffix`. `usesCleartextTraffic="true"` chỉ ở manifest `alpha/claude/debug/dev`, không ở `product`.
- Đọc flavor trong Dart qua `AppFigs` -> `AscBuildFlavor` (`isAlpha/isDev/isProduct/isClaude/isShowTestOption`).
- `flutter run --flavor dev --dart-define=API_BASE_URL=http://10.0.2.2:3000` (emulator).
- `mobile/build.py` -> `tool/build/build_helper.py` (`main_build`): menu hoặc `python build.py dev release`; tăng version (`build_version.txt`, `build_release_notes.txt`), `flutter build apk --flavor <f> --<type> --target-platform android-arm64`, tự gắn `API_BASE_URL` (env hoặc LAN IP máy build cho flavor khác product), `APPCHECK_DEBUG_TOKEN` (env, chỉ non-product), `GOOGLE_SERVER_CLIENT_ID` (env hoặc giá trị mặc định hard-code trong `build_helper.py:219` - Web client ID, không phải secret); phân phối: Firebase App Distribution/Telegram/email (bí mật từ env hoặc `tool/build/build_secrets.json`, `build_auth.json` - đều git-ignored); log ra `build_run.log`.
- `tool/build/build_aab.py`: bundle Play Store (`--flavor product --release`), cảnh báo nếu thiếu `android/key.properties` (ký bằng debug key, Play sẽ từ chối). **Không** truyền `API_BASE_URL` hay `GOOGLE_SERVER_CLIENT_ID` (xem mục 9).
- Release Android bật `isMinifyEnabled` + `isShrinkResources`, proguard-rules.
- `tool/check_strings.py`, `python build.py check-strings`.
- Backend: Docker/compose + Caddy/nginx (mục 3); triển khai VPS chỉ sau khi owner duyệt (README backend: chưa SSH/DNS/deploy).

---

## 6. Nền chung với muvik (`D:\App_Start_Up\music_asc\muvik`)

Cùng bộ khung ASC: cùng thư mục `configs/ controller/ models/ presentation/ repository/ services/ utils/ values/ xml_strings/ tour/`, cùng `PrefStore` + `PrefConst` + `PrefDefaults`, `AppLifecycleService` (observer duy nhất), `AppLog`, `AppLocalize` + `AscLocale` (16 locale), `TourController`/`TourAnchor`, `FeedbackService` + `rate_app_dialog`, `build.py` + `tool/build/build_helper.py`, `tool/check_strings.py`, flavor `alpha/dev/product/claude`. `asc_common` là phần dùng chung (UI primitives, `AscLocale`, `AscPrefs`, `AscBuildFlavor`, `AscLogger`, kết nối, quyền, review, share).

### 6.1 Chỗ gift_flow KHÁC muvik

| Hạng mục | muvik | gift_flow | Ghi chú/rủi ro |
|---|---|---|---|
| Cách trỏ `asc_common` | git dependency ghim commit (`ref: 96a4c3b`, `muvik/pubspec.yaml`) | `path: ../../asc_common` (`pubspec.yaml`) | Phụ thuộc cây thư mục máy dev; CI/máy khác không build được; có thể lệch phiên bản với muvik |
| `dsp_base` (Firebase core + Crashlytics + Analytics + App Check + Remote Config + AdMob + UMP consent) | có, `DspBase.start` có timeout 6s | **không dùng**; chỉ `firebase_core` + `firebase_app_check` gọi trực tiếp ở `AppCheckService` | Không có Crashlytics/Analytics/Remote Config; lỗi chỉ ghi `AscLogger` |
| Bootstrap khởi động | `StartupGate` (`presentation/screen_splash/startup_gate.dart`, 235 dòng): vẽ khung hình đầu ngay, mỗi bước có `timeout`, `critical`, nút Retry; DB/audio khởi tạo ở splash qua `BootstrapService` | `main()` `await` tuần tự toàn bộ rồi mới `runApp` (`main.dart:55-61`); Firebase/App Check init không có timeout | Một bước treo -> cửa sổ trắng (đúng lỗi muvik đã sửa bằng StartupGate) |
| Analytics | `utils/analytics.dart` (270 dòng, cổng chung, validate tên/tham số) + `docs/analytics_spec.md` | **không có** | - |
| Route analytics | `utils/route_analytics.dart`, `routingCallback: RouteAnalytics.onRouting` (`muvik/lib/main.dart:150`) | **không có** | - |
| Sinh chuỗi | `tool/strings_src.py` (nguồn en + vi) + `tool/gen_strings.py` sinh 16 `strings.xml` | **không có**; 16 file XML sửa tay (822 khoá), chỉ `tool/check_strings.py` | 14 locale = bản sao tiếng Anh; dễ lệch khoá; chỉ kiểm `values` và `values-vi` |
| Tài liệu | `docs/screen_map.md` (Figma key -> file -> route -> state), `docs/analytics_spec.md`, `docs/base_packages.md` | `mobile/docs/` **rỗng** | Không có bản đồ màn hình (Figma key -> file -> route) |
| `configs/` | thêm `ads_config.dart`, `legal_config.dart` | không có (chính sách/điều khoản là chuỗi trong XML, `PrivacyScreen/TermsScreen`) | Không có URL chính sách công khai cấu hình được |
| `values/` | thêm `app_dimensions`, `app_typography`, `app_ink_ripple` | chỉ `app_assets/colors/pages/theme/route_name` | - |
| `services/` | `native/` (MethodChannel: audio effects, media library, ringtone, system UI, nudge), `app_ads.dart`, `feedback_service` | `services/application` + `storage`; không có `native/`/ads | Kênh native âm thanh thông báo gọi thẳng `MethodChannel` trong `NotificationService` |
| `utils/` | analytics, route_analytics, legal/share/loading/mood... | `app_localize, app_log, date_fmt, money, text_utils, toast_utils` | - |
| Bootstrap theme | edge-to-edge + `SystemUiChannel.hideNavigationBar` | `SystemUiMode.manual` overlay top (`main.dart:153-158`) | Hành vi tương đương, cài đặt khác |
| Backend | không có | NestJS riêng | Không có chia sẻ code với backend |

### 6.2 Cái đã giống (không cần làm lại)
`AppLifecycleService`, `PrefStore/PrefConst/PrefDefaults`, `AppLog`, `AppLocalize/AscLocale/AppLocaleConfig` (16 locale), `TourController`, `FeedbackService`, `rate_app_dialog`, `build.py`/`build_helper.py`/`build_aab.py`, `check_strings.py`.

---

## 7. Điểm mở rộng và ràng buộc kiến trúc cần giữ

1. Không đọc `appFlavor` trực tiếp - dùng `AppFigs`.
2. Prefs mới: thêm key vào `PrefConst`, mặc định vào `PrefDefaults`, đọc/ghi qua `PrefStore` (riêng token qua secure storage).
3. Mọi observer vòng đời đi qua `AppLifecycleService`. (Lưu ý: `RecordingController` vẫn tự `WidgetsBinding.addObserver` - `recording_controller.dart:100-108` - lệch quy ước.)
4. Chuỗi mới phải có ở `values` và `values-vi` (kiểm bằng `tool/check_strings.py`).
5. Provider AI nằm sau interface `SttProvider/ExtractionProvider/VisionProvider` (`ai/ai.types.ts`); đổi nhà cung cấp không ảnh hưởng app. Tên model lấy từ env (`STT_MODEL/LLM_MODEL/AI_VISION_MODEL`), không hard-code.
6. Mọi endpoint mới cần dữ liệu người dùng: `JwtAuthGuard` + lọc `ownerId` (404 khi không thuộc về); endpoint tốn chi phí AI: `AppCheckGuard` + `QuotasService.reserve/release` + `@Throttle`.

---

## 8. Test hiện có theo lớp

- Mobile (`mobile/test/`): `parsed_gift_test` (decideSave), `speech_logic_test`, `plan_logic_test`, `invitation_test` (thống kê + nhắc lời mời), `notif_logic_test` (QuietHours.contains, EnvelopeAiResult, GiftSort), `scanner_test` (OCR), `utils_test` (Money/TextUtils/GiftRecord), `db_migration_test` (v2->v3), `ui_screens_test` (widget test nhiều màn, dark mode, ngôn ngữ, premium, rate dialog).
- Backend: unit `ai.service.spec.ts`, `vn-amount.spec.ts`, `app-check.verifier.spec.ts`; e2e `test/app.e2e-spec.ts`, `security.e2e-spec.ts`, `sync.e2e-spec.ts` (sql.js in-memory, AI mock); `scripts/smoke-full.mjs`.

---

## 9. Ghi chú trạng thái repo và khoảng trống kiến trúc

- Working tree: rất nhiều file thay đổi/chưa theo dõi (git status: ~80 file; toàn bộ `lib/tour`, `lib/xml_strings/values-*` trừ values/values-vi, `screen_scan/`, `screens_iap/`, `envelope_*`, `app_lifecycle_service.dart`, `pref_store.dart`, widget Kotlin mới, backend `envelope*`/`vision-provider.ts`... đều **untracked**). Commit gần nhất chưa chứa phần "chuẩn hoá theo muvik" và "quét phong bì AI".
- Còn code đã chết sau khi chuyển sang STT trên máy: `AppConfig.speechThresholdDb/minSegmentMs/maxSegmentMs/voiceTimeout` (`app_config.dart:30-37, 25`) không còn nơi dùng trong `lib/`; module backend `voice` vẫn mở nhưng app không gọi.
- `AppConfig.apiBaseUrl` mặc định `http://10.0.2.2:3000` (emulator). Bản `product` build bằng `build_aab.py` không truyền `API_BASE_URL` và `GOOGLE_SERVER_CLIENT_ID` -> app store sẽ trỏ về địa chỉ emulator (và cleartext bị chặn ở product) và nút đăng nhập Google không cấu hình (`GoogleAuthService.isConfigured` false). Ô nhập địa chỉ máy chủ ở `BackupScreen` (`settings_sub_screens.dart:~389`) hiển thị ở mọi flavor kể cả product.
- Mục tiêu của tài liệu này là mô tả hiện trạng; khuyến nghị sửa nằm ở danh sách rủi ro trong báo cáo tổng hợp.
