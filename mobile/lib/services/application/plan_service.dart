import 'package:get/get.dart';

import '../../configs/pref_const.dart';
import '../../configs/pref_defaults.dart';
import '../../utils/analytics.dart';
import '../../utils/toast_utils.dart';
import '../../values/route_name.dart';
import '../storage/pref_store.dart';
import 'api_client.dart';
import 'app_ads.dart';

/// Gói dịch vụ (BR-47). Hạn mức khớp backend (`plan-limits.ts`); server vẫn là nơi quyết định cuối cùng.
class PlanService {
  PlanService._();

  static const free = 'free';
  static const basic = 'basic';
  static const pro = 'pro';

  /// Số phong bì tối đa; hạn mức AI/ngày nằm ở server (free 15 voice + 5 ảnh, basic 30 + 10, pro voice không giới hạn + 30 ảnh).
  static const _maxGifts = {free: 30, basic: 150, pro: 500};

  /// Số ngày dùng thử của gói Free kể từ lúc tạo tài khoản (khớp `FREE_TRIAL_DAYS` ở backend).
  static const trialDays = 20;

  /// Gói hiện tại ('' đã lưu = free).
  static String get plan {
    final p =
        PrefStore.getString(PrefConst.iapDemoPlan, PrefDefaults.iapDemoPlan);
    return _maxGifts.containsKey(p) ? p : free;
  }

  /// Lượt AI còn lại HÔM NAY (từ GET /me); null = chưa biết. Voice gói Pro không giới hạn -> [aiVoiceUnlimited].
  static final aiPhotoLeft = RxnInt();
  static final aiVoiceLeft = RxnInt();
  static final aiVoiceUnlimited = false.obs;

  /// Lấy hạn mức/đã dùng từ server (best-effort, lỗi mạng thì bỏ qua).
  static Future<void> refreshQuota() async {
    try {
      applyMe(await Get.find<ApiClient>().me());
    } catch (_) {}
  }

  static void _applyLimits(Object? l) {
    if (l is! Map) return;
    int? left(Object? m) {
      if (m is! Map) return null;
      final lim = (m['limit'] as num?)?.toInt() ?? 0;
      final used = (m['used'] as num?)?.toInt() ?? 0;
      return lim < 0 ? null : (lim - used).clamp(0, lim);
    }

    aiPhotoLeft.value = left(l['ai_photo']);
    final v = l['ai_voice'];
    aiVoiceUnlimited.value =
        v is Map && ((v['limit'] as num?)?.toInt() ?? 0) < 0;
    aiVoiceLeft.value = left(v);
  }

  static int get maxGifts => _maxGifts[plan]!;

  /// Cả 3 gói đều có AI (quét phong bì + mic) với hạn mức khác nhau; chỉ Free hết dùng thử mới mất.
  static bool get hasAi => !trialExpired;

  /// Hết hạn dùng thử của gói Free (server là nguồn sự thật; chưa đồng bộ lần nào thì coi là chưa hết).
  static DateTime? get trialEndsAt {
    final ms =
        PrefStore.getInt(PrefConst.trialEndsAtMs, PrefDefaults.trialEndsAtMs);
    return ms <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  static bool get trialExpired {
    if (plan != free) return false;
    final e = trialEndsAt;
    return e != null && e.isBefore(DateTime.now());
  }

  /// Số ngày dùng thử còn lại (làm tròn lên); null nếu không áp dụng/chưa biết.
  static int? get trialDaysLeft {
    final e = trialEndsAt;
    if (plan != free || e == null) return null;
    final d = e.difference(DateTime.now());
    return d.isNegative ? 0 : (d.inHours / 24).ceil();
  }

  /// Lưu gói vào máy (cache) + cập nhật ads. KHÔNG báo server: gói thật do server cấp sau khi xác minh Google Play.
  static Future<void> cachePlan(String id) async {
    if (id == free || !_maxGifts.containsKey(id)) {
      await PrefStore.remove(PrefConst.iapDemoPlan);
    } else {
      await PrefStore.setString(PrefConst.iapDemoPlan, id);
    }
    AppAds.refreshHidden();
    Analytics.userPlan(plan);
  }

  /// Gói demo cho bản dev khi không có Google Play: lưu + báo server (cần DEMO_PLAN_ENABLED phía server).
  static Future<void> setDemoPlan(String id) async {
    await cachePlan(id);
    try {
      await Get.find<ApiClient>().setPlan(id);
    } catch (_) {}
  }

  /// Gói là gì theo server (nguồn sự thật): hết hạn / hủy -> tự về Free. Best-effort khi offline.
  static Future<void> syncFromServer() async {
    try {
      final j = await Get.find<ApiClient>().me();
      applyMe(j);
    } catch (_) {}
  }

  /// Áp dụng JSON /me (plan + hạn dùng thử + hạn mức AI còn lại).
  static void applyMe(Map<String, dynamic> j) {
    final p = j['plan'];
    if (p is String) cachePlan(p);
    final t = DateTime.tryParse('${j['trial_ends_at'] ?? ''}');
    PrefStore.setInt(PrefConst.trialEndsAtMs, t?.millisecondsSinceEpoch ?? 0);
    _applyLimits(j['limits']);
  }

  /// Hiện thông báo + mở màn Premium để nâng cấp.
  static void promptUpgrade(String messageKey) {
    Toast.show(messageKey.tr);
    Get.toNamed(RouteName.premium, arguments: {'source': 'quota'});
  }

  /// Chặn tính năng AI khi Free hết dùng thử hoặc đã biết hết lượt hôm nay. Trả true nếu được phép.
  static bool ensureAi({bool voice = true}) {
    if (trialExpired) {
      promptUpgrade('plan_trial_expired');
      return false;
    }
    final left = voice
        ? (aiVoiceUnlimited.value ? null : aiVoiceLeft.value)
        : aiPhotoLeft.value;
    if (left != null && left <= 0) {
      Analytics.quotaReached(voice ? 'ai_voice' : 'ai_photo');
      Toast.show('err_quota'.tr);
      return false;
    }
    return true;
  }

  /// Chuyển lỗi server thành thông báo; trả true nếu đã xử lý.
  static bool handleApiError(ApiException e) {
    if (e.code == 'trial_expired' || e.code == 'plan_required') {
      promptUpgrade('plan_trial_expired');
      return true;
    }
    if (e.code == 'gift_limit_reached') {
      Analytics.quotaReached('envelope');
      promptUpgrade('plan_gift_limit');
      return true;
    }
    return false;
  }
}
