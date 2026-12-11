# Gift Voice - Improvement backlog (audit 2026-12-04)

Phạm vi: `mobile/` (Flutter, GetX, sqflite + outbox) và `backend/` (NestJS), đối chiếu với `D:\App_Start_Up\music_asc\muvik` (cùng ASC base).
Phương pháp: đọc code, `flutter analyze` (19 info, 0 error/warning) và `flutter test` (94 test pass). Mọi `file:line` dưới đây đã được mở và kiểm tra tại thời điểm audit (working tree hiện tại, có thay đổi chưa commit). Không đo hiệu năng trên thiết bị.
Effort: S < 0,5 ngày, M 0,5-2 ngày, L > 2 ngày. Priority: P0 = hỏng tính năng chính, P1 = nên làm sớm, P2 = làm khi rảnh.

## 1. Bảng backlog

| ID | Area | Vấn đề (bằng chứng) | Đề xuất | Effort | Risk | Prio |
|---|---|---|---|---|---|---|
| IMP-01 | Bug / scan | `scan_camera_screen.dart:136-145`: khi `inactive` gọi `c.dispose(); _cam = null;` không `setState`; khi `resumed` hàm return sớm vì `c == null` (dòng 137) nên `_open()` không bao giờ chạy lại. Kéo thanh thông báo / hộp thoại quyền phát sinh `inactive` -> preview chết vĩnh viễn; `CameraPreview` có thể dùng controller đã dispose tới lần rebuild kế. | `inactive/paused`: dispose + `setState(_cam=null,_starting=true)`; `resumed`: `_open()` nếu `_cam == null && _cams.isNotEmpty`. | S | Thấp | P0 |
| IMP-02 | Bug / recording | `recording_controller.dart:456-459`: `_queue = _queue.then((_) => _process(id)).whenComplete(...)`. Nếu `_process` ném (vd `_fail` lỗi DB, dòng 468/533) `_queue` thành future lỗi: mọi `.then` sau đó bị bỏ qua (hàng đợi AI chết đến hết phiên) và `stopSession` (dòng 415) ném khi `await _queue.timeout`. | Thêm `.catchError` ghi `_log.error` trước `whenComplete`. | S | Thấp | P1 |
| IMP-03 | Bug / recording | `recording_controller.dart:363-372` `_pauseListening` gọi `_buffer.reset()` khi app `inactive/paused` (dòng 113): câu đang nói chưa gửi bị mất, kể cả chỉ kéo thanh thông báo. `_speech.cancel()` (dòng 367) không try/catch. | Nếu `_turnOpen && _buffer.hasText` thì `_closeTurn(send: true)`; bọc `cancel()` bằng try/catch. | S | Thấp | P1 |
| IMP-04 | Bug / race | `gift_list_controller.dart:46-71` `reload()` không có token thứ tự; 4 `ever(...)` (dòng 36-39: `filter`, `_gifts.gifts`, `_sync.dataVersion`, `_events.events`) gọi `reload()` song song, kết quả cũ có thể ghi đè kết quả mới (`items.assignAll`) và `loading` tắt sớm. | `int _seq`; sau mỗi `await` kiểm `seq != _seq`. | S | Thấp | P1 |
| IMP-05 | Bug / sync | `sync_service.dart:95` `if (syncing.value) return;`; `schedule()` (dòng 88-92) chỉ debounce 1 lần; `_retryTimer` (dòng 69-71) chỉ chạy khi `!online`. Ghi local trong lúc vòng `while` đang chạy -> lần `sync()` bị bỏ, outbox kẹt tới lần thay đổi/đổi mạng kế. | Cờ `_dirty` chạy lại trong `finally`; timer 30s cũng chạy khi `pendingCount > 0`. | S | Thấp | P1 |
| IMP-06 | Privacy | `notification_service.dart:232` `visibility: NotificationVisibility.public` cho thông báo ongoing; nội dung mở rộng (`surface_updater.dart:95-109`) có tổng tiền, top 3 người mừng kèm tên + số tiền, người kế tiếp -> hiện trên màn hình khoá. Widget cũng lưu tổng thu/chi (`surface_updater.dart:328-331`). | `NotificationVisibility.private` + `publicVersion` chỉ tên app, hoặc công tắc "Hiện số tiền trên màn hình khoá" (mặc định tắt). | S | Thấp | P1 |
| IMP-07 | Privacy / backup | `AndroidManifest.xml` không khai `android:allowBackup` / `dataExtractionRules` / `fullBackupContent` (mặc định cho phép) và `res/xml/` không có file backup. `gift_flow.db` (tên khách + tiền mừng) và SharedPreferences (có `PrefConst.deviceId`, `api_client.dart:92-100`) bị Auto Backup khôi phục sang máy khác (clone `device_id`). | `android:allowBackup="false"` hoặc `dataExtractionRules` loại `database/` + `sharedpref/` (dữ liệu đã có sync). | S | Thấp | P1 |
| IMP-08 | Security | `settings_sub_screens.dart:387-394`: ô "địa chỉ máy chủ" hiện cho MỌI flavor (không gate `AppFigs`; `isShowTestOption` chỉ dùng ở `app_check_service.dart:36`). `ApiClient.setBaseUrl` (`api_client.dart:56-62`) nhận URL tuỳ ý, tự thêm `http://`; Bearer + token App Check gửi tới đó. Cleartext chỉ bật ở manifest `alpha`/`claude`. | Ẩn khối khi `AppFigs.isProduct`; ở product từ chối `http://` và bỏ qua `PrefConst.serverUrl`. | S | Thấp | P1 |
| IMP-09 | Privacy | Ảnh phong bì ghi `envelope_scan.jpg` vào temp (`envelope_scan_controller.dart:143-145`) và xlsx chứa tên khách + tiền (`export_service.dart:110-116`) không bao giờ bị xoá. | Xoá ở `finally` của `_fallback`; dọn `Gift Voice_*.xlsx` sau `share()`/khi mở `ExportScreen`. | S | Thấp | P1 |
| IMP-10 | i18n | Tiền/ngày chỉ kiểu Việt dù có 16 ngôn ngữ: `money.dart:15` hậu tố `' đ'`, `.` ngăn nghìn cứng (dòng 13), `money.dart:29` `'$sign$a đ'`, `,` thập phân cứng (dòng 24); `date_fmt.dart:9,13,16`, `event_detail_screen.dart:539,764`, `gifts_tab.dart:740,869` `DateFormat('dd/MM/yyyy ...')` cứng pattern; `event_detail_screen.dart:355`, `home_tab.dart:333` `.replaceAll('.', ',')`. `Intl.defaultLocale` không được đặt (grep `defaultLocale` trong `lib/` và `asc_common/lib` rỗng). 71 chỗ gọi `Money.format/compact`, 31 chỗ `DateFmt/dd/MM`. | `NumberFormat`/`DateFormat.yMd(locale)` theo locale đang chọn; hậu tố tiền từ string `currency_suffix`; đặt `Intl.defaultLocale` trong `AppLocalize.ensureConfigured` và khi đổi ngôn ngữ. | M | Trung bình (đổi chuỗi hiển thị) | P1 |
| IMP-11 | Nav | `shell_screen.dart` không có `PopScope` (cả `lib/` chỉ có ở `google_sync_dialog.dart:181`, `recording_screen.dart:69`): Back ở tab Sự kiện/Danh sách/Cài đặt thoát app thay vì về Trang chủ (muvik `screen_map.md` P08-01: Back -> Home). | `PopScope` trong `ShellScreen` về tab 0. | S | Thấp | P1 |
| IMP-12 | Bug / startup | `splash_screen.dart:28-31`: `_boot()` không try/catch; `events.load()` ném -> kẹt splash, không retry. Dòng 32-34 ép chờ tối thiểu 1400 ms kể cả khi đã sẵn sàng. | try/catch + nút Thử lại; hạ thời gian chờ (~600 ms). | S | Thấp | P1 |
| IMP-13 | Perf / lists | `gifts_tab.dart:402-436`: `ListView(children: [..., ..._groups(items)])` trong `Obx`, dựng toàn bộ phong bì (tối đa 2000, `gift_repository.dart:339`), mỗi `reload` dựng lại hết. Tương tự `event_detail_screen.dart:129-147`. Cả `presentation/` chỉ có 2 chỗ dùng `ListView.builder/separated/SliverList`. | `CustomScrollView` + `SliverList.builder`. | M | Trung bình (tour anchor, ảnh test) | P1 |
| IMP-14 | Perf / startup | `main.dart:55-62,75`: toàn bộ khởi tạo chạy TRƯỚC `runApp` (`PrefStore.init`, `initializeDateFormatting()` nạp mọi locale, `AppCheckService.init`, `SettingsController.init`, `SyncService.init`, `NotificationService.init`); plugin treo = màn trắng. `shell_screen.dart:147-149` `IndexedStack` dựng cả 4 tab ngay (muvik dùng lazy tabs). | `initializeDateFormatting` chỉ locale hiện hành; đẩy Firebase/Notification ra sau `runApp`; tab lazy. | M | Trung bình | P2 |
| IMP-15 | Perf / DB | `gift_list_controller.dart:57-60` mỗi `reload` chạy 2 truy vấn `search` đầy đủ (lọc + "base" chỉ để đếm và lấy `relationships`); `search` có `LIMIT 2000` mặc định nên `totalCount` ("Tất cả (n)") kẹt ở 2000. | `COUNT(*)` và `SELECT DISTINCT relationship`. | S | Thấp | P2 |
| IMP-16 | Error handling | `api_client.dart:201-212` `_exec` chỉ bắt `SocketException/TimeoutException/ClientException` (`HandshakeException`/TLS rơi ra ngoài). `sync_service.dart:134` `lastError.value = '$e'` có thể hiện raw exception; `api_client.dart:224-225` `'Request failed'`/message server không dịch được hiển thị (`recording_controller.dart:489`). `recording_controller.dart:468,533` lưu chuỗi đã dịch (`'err_offline'.tr`) vào `errorMessage` trong DB nên không đổi theo ngôn ngữ. | Map `IOException` -> `NetworkException`; hiển thị theo `ApiException.code`, lưu key thay vì chuỗi dịch. | M | Thấp | P2 |
| IMP-17 | i18n / tooling | `ar,de,es,fa,fr,it,pt,ru,tr` đủ 822 key nhưng 822/822 dòng trùng bản tiếng Anh (so sánh `values/`); `tool/check_strings.py:11` `LOCALES = ("values", "values-vi")` chỉ kiểm en/vi nên lệch key ở 14 locale còn lại không bị phát hiện. | Kiểm đủ 16 locale (key + placeholder), cảnh báo "bản sao tiếng Anh". Dịch nội dung nằm ngoài backlog. | S | Thấp | P1 |
| IMP-18 | i18n / voice | Ghi âm chỉ chọn locale tiếng Việt: `speech_logic.dart:6` `pickVietnameseLocale`, dùng ở `recording_controller.dart:158` và `gifts_tab.dart:161`; banner `rec_err_no_vi`. Người dùng UI ko/ja/... vẫn bị ép nghe tiếng Việt (có thể là quyết định sản phẩm vì backend `vn-amount.spec.ts` parse tiền tiếng Việt). | Ghi quyết định vào docs; nếu mở rộng: map locale UI -> STT locale + prompt AI. | L | Cao | P2 |
| IMP-19 | RTL | `ar`/`fa` có trong `locale_config.dart:34-35` nhưng có 156 chỗ `EdgeInsets.only(left/right)`/`Alignment.centerLeft|Right`/`Positioned(left|right)`/`TextAlign.left|right`; không dùng `EdgeInsetsDirectional`/`AlignmentDirectional`. `Icons.arrow_back_ios_new_rounded` (`components.dart:57`), `chevron_right_rounded` (`components.dart:402`, `settings_tab.dart:122`) không tự lật. | Chuyển dần component dùng chung (`components.dart`, `ui_kit.dart`, `floating_mic_nav.dart`) sang Directional; thêm test `Directionality.rtl`. Rủi ro thấp tới khi ar/fa được dịch. | L | Trung bình | P2 |
| IMP-20 | A11y | Chỉ 3 `Semantics(` so với ~70 `GestureDetector/InkWell`. 2 `IconButton` thiếu `tooltip`: `event_detail_screen.dart:648`, `plan_screen.dart:662`. Chip/tab vẽ tay bằng `GestureDetector` (`events_tab.dart:207`, `event_detail_screen.dart:273`, `components.dart:867`) không có role/selected; `floating_mic_nav.dart:95-118` mục nav không có `Semantics(selected:)`. | Thêm tooltip; bọc `Semantics(button, selected, label)` ở component chung. | M | Thấp | P2 |
| IMP-21 | UX / touch | Chip lọc `events_tab.dart:207-216` (padding dọc 9 + chữ 13) và tab pill `event_detail_screen.dart:273-278` (padding dọc 10) thấp hơn 48dp; `floating_mic_nav.dart:100` `InkResponse(radius: 40)` không đảm bảo vùng chạm tối thiểu. Muvik có `touch_shape_test.dart`. | `minHeight: 48` / `HitTestBehavior.opaque`; thêm test kích thước chạm. | S | Thấp | P2 |
| IMP-22 | Lifecycle | `recording_controller.dart:100` và `scan_camera_screen.dart:123` tự `addObserver(WidgetsBinding)` dù CLAUDE.md quy định `AppLifecycleService` là observer duy nhất (`app_lifecycle_service.dart:19`). `shell_screen.dart:52` `HomeWidget.widgetClicked.listen(...)` không giữ/huỷ subscription. `RecordingController` là permanent nên `onClose` (gọi `abort()`) không bao giờ chạy. | Dùng `addBackgroundListener`; giữ và huỷ `StreamSubscription`. | S | Thấp | P2 |
| IMP-23 | Test gap | Không test cho `SyncService`, `ApiClient`, `RecordingController`, `EnvelopeScanController`, `ExportService`, `GoogleAuthService`, `SurfaceUpdater`, `DateFmt` (grep tên lớp trong `test/` chỉ khớp `ui_screens_test.dart` hoặc không khớp). `flutter test` in cảnh báo `database has been locked for 0:00:10` lặp lại (DB test không đóng/await thiếu). Backend chỉ có 3 `*.spec.ts` (`ai.service`, `vn-amount`, `app-check.verifier`) + 3 e2e; `gifts`, `events`, `plan`, `invitations`, `auth`, `quotas` không có unit spec. | Thêm test theo Spec IMP-02/04/05/10; điều tra cảnh báo DB lock. | M | Thấp | P1 |
| IMP-24 | Analytics (gap vs muvik) | Gift Voice không có `Analytics`/`RouteAnalytics` (grep `analytics` ở `lib/` rỗng); `GetMaterialApp` (`main.dart:134`) không có `routingCallback`. Muvik: `lib/utils/analytics.dart`, `route_analytics.dart`, `docs/analytics_spec.md`, `test/analytics_test.dart`. | Port gateway (string-only, kiểm tên, không PII: không tên khách/số tiền) + `RouteAnalytics.onRouting` + spec. | M | Thấp | P2 |
| IMP-25 | Docs (gap vs muvik) | `mobile/docs/` trống; muvik có `docs/screen_map.md`, `analytics_spec.md`, `base_packages.md`. | Tạo `mobile/docs/screen_map.md` (key -> file -> route -> states) từ `values/app_pages.dart`. | S | Không | P2 |
| IMP-26 | Tooling (gap vs muvik) | Không có `tool/gen_strings.py` + `strings_src.py` (muvik sinh XML từ một nguồn); 16 XML sửa tay dễ lệch (IMP-17). Không có `lib/configs/legal_config.dart` (Gift Voice để `supportEmail` ở `app_config.dart:12`). | Nhập `gen_strings.py`; cân nhắc `legal_config.dart`. | M | Thấp | P2 |
| IMP-27 | Startup (gap vs muvik) | Muvik có `presentation/screen_splash/startup_gate.dart` (mỗi bước có timeout, bước không critical bị bỏ qua, có Retry) + `startup_gate_test.dart`/`startup_flow_test.dart`; Gift Voice chạy tuần tự trước `runApp` (IMP-14). | Port `StartupGate` + test; đưa bước của `main.dart` vào `StartupStep`. | M | Trung bình | P2 |
| IMP-28 | Lint | `flutter analyze`: 19 info, gồm `use_build_context_synchronously` (`invitation_sheet.dart:308`, `plan_screen.dart:943`, `plan_sheets.dart:342,644` - dùng `Get.context` sau `await`), `use_key_in_widget_constructors` (`invitation_sheet.dart:28`), `deprecated_member_use` (`settings_tab.dart:47` `cacheExtent`), `curly_braces_in_flow_control_structures` (`envelope_picker_screen.dart:59`, `scan_camera_screen.dart:150`), import thừa. | Dọn trong một PR nhỏ. | S | Thấp | P2 |
| IMP-29 | Hygiene | `mobile/build_run.log` bị commit (`9cf341e chore: add build and run log file`); `backend/tsconfig.build.tsbuildinfo` đang bị sửa trong `git status`. | Đưa vào `.gitignore` nếu là artefact build. | S | Không | P2 |

## 2. Spec cho 12 mục nhỏ/vừa an toàn

### Spec IMP-01 - Camera mở lại sau `inactive`
- Acceptance: (1) `inactive` -> controller dispose và UI hiện loading, không còn `CameraPreview` dùng controller đã dispose; (2) `resumed` -> preview hiển thị lại; (3) rời màn giữa lúc `_open()` không rò controller.
- Files: `lib/presentation/screen_scan/scan_camera_screen.dart` (`didChangeAppLifecycleState`, `_open`).
- Sửa: `inactive/paused`: `final c=_cam; if(c==null)return; setState((){_cam=null;_starting=true;}); c.dispose();`. `resumed`: `if(_cam==null && _cams.isNotEmpty && !_denied) _open();`. Cờ `_opening` chặn gọi `_open()` đồng thời.
- Test: tách quyết định thành hàm thuần `cameraActionFor(state, hasCam, camsEmpty)` và unit test chuỗi inactive -> resumed gọi `open`.

### Spec IMP-02 - Hàng đợi AI không chết khi một lượt lỗi
- Acceptance: `_process` ném -> các lượt sau vẫn chạy; `_inFlight` luôn giảm; `stopSession` không ném.
- Files: `lib/controller/recording_controller.dart:456-459`.
- Sửa: `_queue = _queue.then((_) => _process(id)).catchError((Object e, StackTrace st) { _log.error('process failed', e, st); }).whenComplete(() => _inFlight--);`
- Test: `test/recording_queue_test.dart`: `ApiClient` giả (`parseGift` ném ở lượt 1, trả kết quả ở lượt 2); assert lượt 2 xử lý và `inFlight == 0`. Nếu khó dựng controller, trích hàm thuần `chain(prev, job)` và test.

### Spec IMP-03 - Không mất câu đang nói khi app xuống nền
- Acceptance: có chữ trong `_buffer` lúc `inactive/paused` -> được gửi thành 1 phong bì `processing`; không có chữ -> như cũ; `_speech.cancel()` lỗi không ném.
- Files: `lib/controller/recording_controller.dart:363-372`.
- Sửa: `if (_turnOpen && _buffer.hasText) { _closeTurn(send: true); return; }` trước logic cũ; bọc `cancel()` try/catch.
- Test: mở rộng `test/speech_logic_test.dart` (đã có `TurnBuffer`): sau `onResult('anh Nam 500 nghìn')` + pause, `onUtterance` gọi đúng 1 lần.

### Spec IMP-04 - `GiftListController.reload` chống kết quả cũ
- Acceptance: hai `reload()` liên tiếp với filter khác nhau, lần 1 xong sau lần 2 -> `items` là kết quả lần 2; `loading` chỉ tắt khi lần mới nhất xong.
- Files: `lib/controller/gift_list_controller.dart` (`reload`, thêm `int _seq`).
- Sửa: `final seq = ++_seq;` đầu hàm; sau mỗi `await`: `if (_disposed || seq != _seq) return;`; `finally` chỉ tắt `loading` khi `seq == _seq`.
- Test: `test/gift_list_controller_test.dart` với `sqflite_common_ffi` (đã có ở `db_migration_test.dart`), `GiftRepository` thật trên DB in-memory; đổi filter nhanh 2 lần.

### Spec IMP-05 - Sync không bỏ sót thay đổi khi đang chạy
- Acceptance: ghi local lúc `sync()` đang chạy -> sync chạy lại ngay sau khi xong; `pendingCount` về 0.
- Files: `lib/services/application/sync_service.dart` (`sync`, `_retryTimer`).
- Sửa: `bool _dirty`; đầu `sync()`: `if (syncing.value) { _dirty = true; return; }`; cuối `finally`: `if (_dirty) { _dirty = false; scheduleMicrotask(sync); }`. Timer: `if (!online.value || pendingCount.value > 0) sync();`.
- Test: `test/sync_service_test.dart` với `ApiClient(client: MockClient(...))` (constructor nhận sẵn `http.Client`), `putGift` chậm, enqueue thêm giữa chừng; assert cả 2 được đẩy.

### Spec IMP-06 - Ẩn nội dung nhạy cảm trên màn hình khoá
- Acceptance: ongoing notification dùng `NotificationVisibility.private` + `publicVersion` chỉ có tên app; công tắc "Hiện số tiền trên màn hình khoá" trong cài đặt thông báo (mặc định tắt).
- Files: `lib/services/application/notification_service.dart:232`, `lib/models/data_models/notif_prefs.dart`, `lib/configs/pref_const.dart`, `lib/controller/settings_controller.dart`, `lib/presentation/screens_settings/notification_settings_screen.dart`, strings `values*/`.
- Test: `test/notif_logic_test.dart`: hàm chọn `visibility` theo `NotifPrefs.showOnLockScreen`.

### Spec IMP-07 - Tắt Auto Backup dữ liệu cục bộ
- Acceptance: merged manifest có `android:allowBackup="false"` (hoặc `dataExtractionRules` loại `database/` + `sharedpref/`).
- Files: `android/app/src/main/AndroidManifest.xml` (`<application>`); nếu dùng rules: `android/app/src/main/res/xml/data_extraction_rules.xml`.
- Test: `./gradlew :app:processProductReleaseManifest` rồi kiểm merged manifest (thêm vào checklist build).

### Spec IMP-08 - Khoá ô địa chỉ máy chủ ở bản product
- Acceptance: `AppFigs.isProduct` -> khối server không hiển thị, `setBaseUrl` bỏ qua, `loadBaseUrl` bỏ qua pref cũ, `http://` bị từ chối; alpha/dev/claude giữ nguyên.
- Files: `lib/presentation/screens_settings/settings_sub_screens.dart:~375-405`, `lib/services/application/api_client.dart:50-62`.
- Test: `AppFigs.isProduct` là `const` nên inject `allowOverride` (mặc định `!AppFigs.isProduct`) vào `ApiClient`; unit test bằng `SharedPreferences.setMockInitialValues`.

### Spec IMP-09 - Dọn file tạm chứa dữ liệu cá nhân
- Acceptance: sau `_fallback` không còn `envelope_scan.jpg`; sau chia sẻ/đóng `ExportScreen` không còn `Gift Voice_*.xlsx`.
- Files: `lib/controller/envelope_scan_controller.dart:140-155` (`finally` xoá file), `lib/services/application/export_service.dart` (thêm `cleanup()`), gọi từ `ExportScreen`.
- Test: `test/export_service_test.dart` với `path_provider` giả trả thư mục tạm; tạo 2 file, `cleanup()`, assert rỗng.

### Spec IMP-10 - Tiền/ngày theo ngôn ngữ
- Acceptance: `Money.format(2000000)` ở `vi` = `2.000.000 đ`, ở `en` = `2,000,000` + hậu tố từ `currency_suffix`; `DateFmt.display('2026-12-04')` ở `vi` = `04/12/2026`, ở `en_US` = `12/4/2026`; `Money.parse` vẫn nhận mọi định dạng. Không còn `DateFormat('dd/MM...')` hay `.replaceAll('.', ',')` trong `presentation/`.
- Files: `lib/utils/money.dart`, `lib/utils/date_fmt.dart`, `lib/utils/app_localize.dart` (đặt `Intl.defaultLocale`), thay ở `event_detail_screen.dart:355,539,764`, `home_tab.dart:333`, `gifts_tab.dart:740,869`; thêm key `currency_suffix` vào mọi `values*/strings.xml`.
- Test: mở rộng `test/utils_test.dart` theo từng locale (gọi `initializeDateFormatting`) cho `Money.format/compact` và `DateFmt`.

### Spec IMP-11 - Back trên tab khác về Trang chủ
- Acceptance: tab != 0: Back về tab 0, không thoát app; tab 0: thoát như cũ.
- Files: `lib/presentation/screen_shell/shell_screen.dart` (`ShellScreen.build`, trong `Obx`).
- Sửa: `PopScope(canPop: c.index.value == 0, onPopInvokedWithResult: (didPop, _) { if (!didPop) c.go(0); }, child: Scaffold(...))`.
- Test: `test/ui_screens_test.dart` (đã có harness shell): `c.go(2)`, `await t.binding.handlePopRoute()`, assert `c.index.value == 0`.

### Spec IMP-12 - Splash không kẹt khi khởi động lỗi
- Acceptance: `events.load()` lỗi -> hiện thông báo + nút "Thử lại" (key mới `splash_retry`); thời gian chờ tối thiểu <= 600 ms.
- Files: `lib/presentation/screen_splash/splash_screen.dart` (`_boot`, `build`), strings `values/` + `values-vi/` (+ locale khác theo `check_strings.py`).
- Test: widget test với `EventController` giả ném lỗi lần 1: thấy nút retry; bấm -> điều hướng `RouteName.shell`.

(IMP-13 và IMP-17 cũng đủ nhỏ để làm trực tiếp theo cột Đề xuất: IMP-17 chỉ sửa `tool/check_strings.py:11` + vòng lặp so key/placeholder; test = chạy script, hiện phải pass 822 key đồng nhất. IMP-13: acceptance = với 2000 bản ghi, frame đầu của `GiftsTab` dựng < 40 tile, tour anchor/chọn nhiều/nhóm theo ngày giữ nguyên; files `gifts_tab.dart:394-436`, `event_detail_screen.dart:129-147`.)

## 3. Những gì không kết luận được / đã kiểm và đạt
- Không đo hiệu năng thực trên thiết bị; mức ưu tiên IMP-13/14 dựa trên cấu trúc code.
- Backend chỉ rà nhanh: `helmet`, CORS, `ThrottlerModule` có (`app.setup.ts:21-23`, `app.module.ts:42`); không thấy log transcript/tên/token.
- Mobile không log PII: `AppLog.info` chỉ in khi debug (`app_log.dart:11`), không có `print(`/`debugPrint(` nơi khác.
- Token lưu bằng `flutter_secure_storage` (`api_client.dart:106-113`) - đạt; chỉ `device_id` ở SharedPreferences (IMP-07).
- Chuỗi hard-code: quét `Text('...')` trong `presentation/` chỉ thấy emoji và hint URL dev (`settings_sub_screens.dart:393`), không có chuỗi tiếng Việt/Anh cứng. Text tab/nav có `maxLines`+`ellipsis`; chip lọc nằm trong `SingleChildScrollView` ngang nên không tràn.
- `ThemeMode.light` cố định ở `main.dart:125` (theme động qua `AppTheme.current`) - chưa xác minh dark mode nên không đưa vào backlog.
