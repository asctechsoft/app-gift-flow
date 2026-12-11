import '../configs/currency_config.dart';
import '../repository/plan_repository.dart';
import '../utils/money.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import '../models/data_models/gift_event.dart';
import '../repository/event_repository.dart';
import '../repository/gift_repository.dart';
import '../services/application/sync_service.dart';
import '../utils/analytics.dart';
import '../utils/event_pick.dart';
import 'settings_controller.dart';

/// Danh sách sự kiện + sự kiện đang chọn (permanent).
class EventController extends GetxController {
  EventController(this._repo, this._giftRepo, this._settings, this._sync);

  final EventRepository _repo;
  final GiftRepository _giftRepo;
  final SettingsController _settings;
  final SyncService _sync;
  static const _uuid = Uuid();

  final RxList<GiftEvent> events = <GiftEvent>[].obs;
  final Rxn<GiftEvent> active = Rxn<GiftEvent>();
  final RxBool loaded = false.obs;

  /// Tổng tiền confirmed theo từng sự kiện (hiển thị ở danh sách sự kiện).
  final RxMap<String, int> totals = <String, int>{}.obs;

  /// Thống kê đầy đủ theo từng sự kiện (số phong bì, số khách, tổng tiền).
  final RxMap<String, EventStats> statsById = <String, EventStats>{}.obs;

  @override
  void onInit() {
    super.onInit();
    ever(_sync.dataVersion, (_) => load());
    // Tiền tệ ngữ cảnh của các màn theo sự kiện hiện hành (F-17).
    ever<GiftEvent?>(active, (_) => _syncMoneyContext());
    ever(_settings.defaultCurrencyPref, (_) => _syncMoneyContext());
    ever(_settings.locale, (_) => _syncMoneyContext());
  }

  void _syncMoneyContext() => Money.current = active.value?.currency ?? _settings.defaultCurrency;

  /// Sự kiện đã có phong bì / khoản kế hoạch / ngân sách? Có thì khoá đổi tiền tệ (BR-48).
  Future<bool> hasMoneyData(String eventId) async {
    final e = events.firstWhereOrNull((x) => x.id == eventId);
    if (e?.budgetVnd != null) return true;
    final gifts = await _giftRepo.list(eventId, limit: 1);
    if (gifts.isNotEmpty) return true;
    final items = await Get.find<PlanRepository>().items(eventId);
    return items.isNotEmpty;
  }

  Future<void> load() async {
    events.assignAll(await _repo.list());
    final id = _settings.activeEventId;
    // Chỉ giữ lựa chọn cũ khi người dùng tự chọn (ghim) và sự kiện còn tồn tại (BR-43).
    GiftEvent? a;
    if (_settings.activeEventPinned) {
      a = events.firstWhereOrNull((e) => e.id == id);
      if (a == null) await _settings.setActiveEventPinned(false);
    }
    a ??= pickDefaultEvent(events, DateTime.now());
    active.value = a;
    await _settings.setActiveEventId(a?.id);
    await refreshTotals();
    _syncMoneyContext();
    loaded.value = true;
    Analytics.userEventCount(events.length);
  }

  /// Người dùng chọn thủ công một sự kiện làm sự kiện hiện hành (được ghim).
  Future<void> setActive(String id) async {
    await _activate(id);
    Analytics.eventSwitch();
  }

  Future<void> _activate(String id) async {
    await _settings.setActiveEventId(id);
    await _settings.setActiveEventPinned(true);
    active.value = events.firstWhereOrNull((e) => e.id == id);
  }

  /// Tạo mới (id null) hoặc sửa. Trả sự kiện đã lưu.
  Future<GiftEvent> save({
    String? id,
    required String name,
    required String type,
    required String eventDate,
    String? location,
    String? currency,
  }) async {
    final loc = (location ?? '').trim();
    GiftEvent e;
    if (id == null) {
      e = GiftEvent(
        id: _uuid.v4(),
        name: name.trim(),
        type: type,
        eventDate: eventDate,
        location: loc.isEmpty ? null : loc,
        currency: CurrencyConfig.normalize(currency ?? _settings.defaultCurrency),
      );
    } else {
      e = events.firstWhere((x) => x.id == id).copyWith(
            name: name.trim(),
            type: type,
            eventDate: eventDate,
            location: loc.isEmpty ? null : loc,
            // Chỉ đổi được khi sự kiện còn trống; người gọi đã kiểm (hasMoneyData).
            currency: currency == null ? null : CurrencyConfig.normalize(currency),
          );
    }
    await _repo.save(e);
    _sync.schedule();
    await load();
    // Sự kiện đầu tiên / vừa tạo tự được chọn làm active.
    if (id == null) await _activate(e.id);
    if (id == null) {
      Analytics.eventCreate(type);
    } else {
      Analytics.eventEdit();
    }
    return e;
  }

  /// Đặt / xoá (null) tổng ngân sách dự kiến của kế hoạch.
  Future<void> setBudget(String eventId, int? budget) async {
    final e = events.firstWhereOrNull((x) => x.id == eventId);
    if (e == null) return;
    await _repo.save(e.copyWith(budgetVnd: budget));
    _sync.schedule();
    await load();
    Analytics.eventBudgetSet();
  }

  Future<void> setClosed(GiftEvent e, bool closed) async {
    await _repo.save(e.copyWith(status: closed ? 'closed' : 'active'));
    _sync.schedule();
    await load();
    Analytics.eventClose(closed: closed);
  }

  Future<void> delete(GiftEvent e) async {
    await _repo.softDelete(e.id);
    _sync.schedule();
    await load();
    Analytics.eventDelete();
  }

  Future<void> refreshTotals() async {
    final m = <String, int>{};
    final all = <String, EventStats>{};
    // Duyệt bản sao: `await` ở giữa vòng lặp, trong lúc đó `load()` khác có thể assignAll(events) -> ConcurrentModificationError.
    for (final e in events.toList()) {
      final st = await _giftRepo.stats(e.id);
      m[e.id] = st.totalVnd;
      all[e.id] = st;
    }
    totals.assignAll(m);
    statsById.assignAll(all);
  }
}
