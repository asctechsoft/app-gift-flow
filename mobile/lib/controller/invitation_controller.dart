import '../configs/currency_config.dart';
import 'settings_controller.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import '../models/data_models/invitation.dart';
import '../repository/invitation_repository.dart';
import '../services/application/sync_service.dart';
import '../utils/analytics.dart';

/// Lịch đi mừng: danh sách lời mời + phân tích + nhắc lịch.
class InvitationController extends GetxController {
  InvitationController(this._repo, this._sync) : _settings = Get.find<SettingsController>();

  final InvitationRepository _repo;
  final SyncService _sync;
  final SettingsController _settings;
  static const _uuid = Uuid();

  final RxList<Invitation> all = <Invitation>[].obs;
  final Rx<InvitationStats> stats = InvitationStats.compute(
    const [],
    DateTime.now(),
  ).obs;

  /// upcoming | attended | skipped | all
  final RxString filter = 'upcoming'.obs;
  final RxBool loaded = false.obs;

  @override
  void onInit() {
    super.onInit();
    ever(_sync.dataVersion, (_) => load());
    ever(_settings.defaultCurrencyPref, (_) => load());
    ever(_settings.locale, (_) => load());
    load();
  }

  /// Danh sách theo bộ lọc hiện tại (sắp tới: tăng dần; đã đi/bỏ qua/tất cả: mới nhất trước).
  List<Invitation> get visible {
    final f = filter.value;
    final l = all.where((i) => f == 'all' || i.status == f).toList();
    if (f == 'upcoming') return l;
    return l.reversed.toList();
  }

  int count(String f) =>
      f == 'all' ? all.length : all.where((i) => i.status == f).length;

  Future<void> load() async {
    final list = await _repo.all();
    all.assignAll(list);
    stats.value = InvitationStats.compute(list, DateTime.now(), currency: _settings.defaultCurrency);
    loaded.value = true;
    // Nhắc được SurfaceUpdater đặt lại khi stats đổi.
  }

  Invitation newInvitation({
    required String personName,
    required String eventDate,
    String? relationship,
    String occasion = 'wedding',
    String? eventTime,
    String? location,
    int plannedVnd = 0,
    String? currency,
    String? note,
  }) => Invitation(
    id: _uuid.v4(),
    personName: personName.trim(),
    relationship: _clean(relationship),
    occasion: occasion,
    eventDate: eventDate,
    eventTime: eventTime,
    location: _clean(location),
    plannedVnd: plannedVnd,
    currency: CurrencyConfig.normalize(currency ?? _settings.defaultCurrency),
    note: _clean(note),
  );

  Future<void> save(Invitation i, {String? statusEvent}) async {
    final isNew = !all.any((x) => x.id == i.id);
    await _repo.save(
      i.copyWith(
        personName: i.personName.trim(),
        relationship: _clean(i.relationship),
        location: _clean(i.location),
        note: _clean(i.note),
      ),
    );
    _sync.schedule();
    await load();
    if (statusEvent != null) {
      Analytics.inviteStatus(statusEvent);
    } else {
      Analytics.inviteSave(isNew: isNew);
    }
  }

  Future<void> delete(String id) async {
    await _repo.delete(id);
    _sync.schedule();
    await load();
    Analytics.inviteDelete();
  }

  Future<void> undoDelete(String id) async {
    await _repo.restore(id);
    _sync.schedule();
    await load();
  }

  /// Đánh dấu đã đi + số tiền đã mừng thực tế.
  Future<void> markAttended(Invitation i, int givenVnd) => save(
    i.copyWith(status: InviteState.attended, givenVnd: givenVnd),
    statusEvent: 'attended',
  );

  Future<void> markSkipped(Invitation i) =>
      save(i.copyWith(status: InviteState.skipped), statusEvent: 'skipped');

  Future<void> reopen(Invitation i) =>
      save(i.copyWith(status: InviteState.upcoming), statusEvent: 'reopen');

  static String? _clean(String? s) {
    final t = (s ?? '').trim();
    return t.isEmpty ? null : t;
  }
}
