// Kiểm tra cổng Analytics: mọi helper sinh tên event hợp lệ cho Firebase, tham số chỉ là chuỗi, không lộ dữ liệu cá nhân.
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_flow/utils/analytics.dart';

void main() {
  final sent = <String, Map<String, Object>?>{};

  setUp(() {
    sent.clear();
    Analytics.setEventSinkForTest((name, params) => sent[name] = params, propSink: (n, v) => sent['prop:$n'] = {'v': v});
  });
  tearDown(Analytics.resetEventSinkForTest);

  test('Tên event hợp lệ theo luật Firebase', () {
    expect(Analytics.isValidEventName('gift_add'), isTrue);
    expect(Analytics.isValidEventName('1abc'), isFalse);
    expect(Analytics.isValidEventName('google_x'), isFalse);
    expect(Analytics.isValidEventName('a' * 41), isFalse);
  });

  test('Mọi helper gửi event hợp lệ (assert của cổng sẽ nổ nếu tên/tham số sai)', () {
    Analytics.screenView('/shell');
    Analytics.splashView();
    Analytics.splashEnd('shell');
    Analytics.languageSelect('vi', fromSettings: false);
    Analytics.onboardingView(1);
    Analytics.onboardingNext(1);
    Analytics.onboardingComplete();
    Analytics.loginView('onboarding');
    Analytics.loginTap('settings');
    Analytics.loginResult('success', source: 'settings');
    Analytics.loginSkip();
    Analytics.logout();
    for (final tab in ['home', 'events', 'list', 'me']) {
      Analytics.navTap(tab);
      Analytics.tabView(tab);
    }
    Analytics.micFabTap();
    Analytics.buttonTap('home', 'quick_scan');
    Analytics.eventCreate('wedding');
    Analytics.eventEdit();
    Analytics.eventDelete();
    Analytics.eventClose(closed: true);
    Analytics.eventSwitch();
    Analytics.eventBudgetSet();
    Analytics.eventExpectedSet();
    Analytics.eventDetailTab('gifts');
    for (final m in ['voice', 'manual', 'quick', 'scan']) {
      Analytics.giftAdd(m);
    }
    Analytics.giftEdit();
    Analytics.giftDelete(bulk: true);
    Analytics.giftUndoDelete();
    Analytics.giftConfirm(bulk: false);
    Analytics.giftSearch();
    Analytics.giftFilterApply();
    Analytics.giftFilterReset();
    Analytics.giftSort('amountDesc');
    Analytics.giftSelectMode(3);
    Analytics.giftView('list');
    Analytics.recordStart();
    Analytics.recordResult('saved', 2);
    Analytics.recordRetry();
    Analytics.recordOpenSettings();
    Analytics.scanStart('camera');
    Analytics.scanResult('success');
    Analytics.scanConfirm();
    Analytics.planView('budget');
    Analytics.planItemSave(isNew: true);
    Analytics.planItemDelete();
    Analytics.planBudgetSet();
    Analytics.planTemplateApply();
    Analytics.planGuestSave(isNew: false);
    Analytics.planGuestDelete();
    Analytics.planGuestsBulkAdd(12);
    Analytics.planGuestStatus('confirmed');
    Analytics.planMenuTap('template');
    Analytics.inviteSave(isNew: true);
    Analytics.inviteDelete();
    Analytics.inviteStatus('attended');
    Analytics.inviteFilter('upcoming');
    Analytics.statisticsTab('overview');
    Analytics.exportBuild('xlsx');
    Analytics.exportShare();
    Analytics.premiumView('settings_banner');
    Analytics.premiumClose();
    Analytics.premiumPlanSelect('pro');
    Analytics.purchaseStart('pro');
    Analytics.purchaseResult('pro', 'success');
    Analytics.restoreTap();
    Analytics.manageSubscriptionTap();
    Analytics.quotaReached('envelope');
    Analytics.settingsThemeSelect('dark');
    Analytics.settingsToggle('auto_save', true);
    Analytics.settingsSelect('notif_sound', 'classic');
    Analytics.settingsRowTap('notifications');
    Analytics.backupSyncTap();
    Analytics.backupRestoreTap();
    Analytics.widgetPin('today');
    Analytics.legalOpen('privacy');
    Analytics.rateSubmit(5, storeOpened: true);
    Analytics.rateDismiss();
    Analytics.feedbackSubmit(opened: true);
    Analytics.tourStepView(0, 1);
    Analytics.tourAction(0, 1, 'next');
    Analytics.userLanguage('vi');
    Analytics.userTheme('dark');
    Analytics.userPlan('pro');
    Analytics.userSignedIn(true);
    Analytics.userEventCount(3);
    expect(sent.length, greaterThan(60));
    for (final e in sent.entries) {
      if (e.key.startsWith('prop:')) continue;
      expect(Analytics.isValidEventName(e.key), isTrue, reason: e.key);
    }
  });

  test('Dải (bucket) số lượng ổn định', () {
    expect(Analytics.countBucket(0), '0');
    expect(Analytics.countBucket(5), '1-10');
    expect(Analytics.countBucket(50), '11-50');
    expect(Analytics.countBucket(200), '51-200');
    expect(Analytics.countBucket(1000), '201-1000');
    expect(Analytics.countBucket(5000), '1000+');
  });

  test('Không có Firebase: gửi event không ném lỗi', () {
    Analytics.resetEventSinkForTest();
    expect(() => Analytics.giftAdd('manual'), returnsNormally);
    expect(() => Analytics.userPlan('free'), returnsNormally);
  });
}
