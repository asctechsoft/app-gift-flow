// BR-47: hạn mức gói, dùng thử Free 20 ngày, lượt AI còn lại theo ngày.
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_flow/configs/pref_const.dart';
import 'package:gift_flow/services/application/plan_service.dart';
import 'package:gift_flow/services/storage/pref_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrefStore.init();
    PlanService.aiPhotoLeft.value = null;
    PlanService.aiVoiceLeft.value = null;
    PlanService.aiVoiceUnlimited.value = false;
  });

  test('số phong bì tối đa: Free 30, Basic 150, Pro 500', () async {
    expect(PlanService.maxGifts, 30);
    await PlanService.cachePlan('basic');
    expect(PlanService.maxGifts, 150);
    await PlanService.cachePlan('pro');
    expect(PlanService.maxGifts, 500);
  });

  test('Free còn trong 20 ngày dùng thử: có AI; hết hạn: không', () async {
    final now = DateTime.now();
    PlanService.applyMe({
      'plan': 'free',
      'trial_ends_at': now.add(const Duration(days: 5)).toUtc().toIso8601String(),
    });
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(PlanService.trialExpired, isFalse);
    expect(PlanService.hasAi, isTrue);
    expect(PlanService.trialDaysLeft, inInclusiveRange(4, 5));

    PlanService.applyMe({
      'plan': 'free',
      'trial_ends_at': now.subtract(const Duration(days: 1)).toUtc().toIso8601String(),
    });
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(PlanService.trialExpired, isTrue);
    expect(PlanService.hasAi, isFalse);
    expect(PlanService.trialDaysLeft, 0);
  });

  test('gói trả phí không bị hết dùng thử dù mốc cũ còn lưu', () async {
    await PrefStore.setInt(PrefConst.trialEndsAtMs, DateTime.now().subtract(const Duration(days: 30)).millisecondsSinceEpoch);
    await PlanService.cachePlan('basic');
    expect(PlanService.trialExpired, isFalse);
    expect(PlanService.hasAi, isTrue);
  });

  test('lượt AI còn lại trong ngày và voice Pro không giới hạn', () {
    PlanService.applyMe({
      'plan': 'free',
      'limits': {
        'ai_photo': {'limit': 5, 'used': 2},
        'ai_voice': {'limit': 15, 'used': 15},
      },
    });
    expect(PlanService.aiPhotoLeft.value, 3);
    expect(PlanService.aiVoiceLeft.value, 0);
    expect(PlanService.ensureAi(), isFalse); // hết voice hôm nay
    expect(PlanService.ensureAi(voice: false), isTrue); // còn ảnh

    PlanService.applyMe({
      'plan': 'pro',
      'limits': {
        'ai_photo': {'limit': 30, 'used': 0},
        'ai_voice': {'limit': -1, 'used': 0},
      },
    });
    expect(PlanService.aiVoiceUnlimited.value, isTrue);
    expect(PlanService.aiVoiceLeft.value, isNull);
    expect(PlanService.ensureAi(), isTrue);
  });
}
