import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../configs/app_config.dart';
import '../../utils/analytics.dart';
import 'api_client.dart';
import 'plan_service.dart';

/// Kết quả một lần mua để màn Premium hiện thông báo.
enum PurchaseOutcome { success, cancelled, pending, failed }

/// Mua gói qua Google Play Billing (đăng ký tháng). Luồng: mua -> nhận purchase token từ Play ->
/// gửi server xác minh -> server cấp gói -> app đồng bộ gói + hoàn tất giao dịch (acknowledge).
/// Server là nơi quyết định cuối cùng; app chỉ cache gói để dựng UI/ads.
class BillingService {
  BillingService._();

  static final _iap = InAppPurchase.instance;
  static StreamSubscription<List<PurchaseDetails>>? _sub;
  static final Map<String, ProductDetails> _products = {};
  static PurchaseDetails? _current; // giao dịch gói đang dùng (để nâng/hạ cấp)
  static bool _storeOk = false;

  /// Kết quả mua gần nhất (UI lắng nghe). Null khi chưa có.
  static final lastOutcome = Rxn<PurchaseOutcome>();

  /// Đang xử lý một giao dịch (hiện loading).
  static final busy = false.obs;

  static const productIds = {
    PlanService.basic: AppConfig.playBasicProductId,
    PlanService.pro: AppConfig.playProProductId,
  };

  /// Store có dùng được và đã có sản phẩm thật để mua không.
  static bool get available => _storeOk && _products.isNotEmpty;

  /// Giá hiển thị theo store (đúng tiền tệ/thuế), null = dùng giá mặc định của UI.
  static String? priceOf(String plan) => _products[productIds[plan]]?.price;

  /// Khởi động: nghe luồng giao dịch, tải sản phẩm, khôi phục giao dịch còn hiệu lực. Không ném lỗi.
  static Future<void> init() async {
    if (_sub != null) return;
    try {
      _storeOk = await _iap.isAvailable();
      if (!_storeOk) return;
      _sub = _iap.purchaseStream.listen(_onPurchases,
          onError: (Object e) => debugPrint('Billing stream: $e'));
      await _loadProducts();
      await _iap
          .restorePurchases(); // giao dịch còn hiệu lực -> stream restored -> server xác minh lại
    } catch (e) {
      debugPrint('Billing init failed: $e');
    }
  }

  static Future<void> _loadProducts() async {
    final r = await _iap.queryProductDetails(productIds.values.toSet());
    for (final p in r.productDetails) {
      _products[p.id] = p;
    }
    if (r.notFoundIDs.isNotEmpty)
      debugPrint('Billing: chưa có sản phẩm ${r.notFoundIDs}');
  }

  /// Bắt đầu mua [plan] (basic/pro). Kết quả về qua [lastOutcome] khi Play phản hồi.
  static Future<void> buy(String plan) async {
    final id = productIds[plan];
    if (id == null) return;
    if (!_storeOk) await init();
    if (_products[id] == null) await _loadProducts();
    final pd = _products[id];
    if (pd == null) {
      lastOutcome.value = PurchaseOutcome.failed;
      Analytics.purchaseResult(plan, 'unavailable');
      return;
    }
    Analytics.purchaseStart(plan);
    busy.value = true;
    try {
      GooglePlayPurchaseDetails? old;
      final c = _current;
      if (c is GooglePlayPurchaseDetails && c.productID != id) old = c;
      final param = GooglePlayPurchaseParam(
        productDetails: pd,
        changeSubscriptionParam: old == null
            ? null
            : ChangeSubscriptionParam(
                oldPurchaseDetails: old,
                replacementMode: ReplacementMode.withTimeProration),
      );
      await _iap.buyNonConsumable(purchaseParam: param);
    } catch (e) {
      debugPrint('Billing buy failed: $e');
      busy.value = false;
      lastOutcome.value = PurchaseOutcome.failed;
      Analytics.purchaseResult(plan, 'failed');
    }
  }

  /// Khôi phục giao dịch (đổi máy / cài lại).
  static Future<void> restore() async {
    Analytics.restoreTap();
    if (!_storeOk) await init();
    if (!_storeOk) return;
    try {
      await _iap.restorePurchases();
    } catch (e) {
      debugPrint('Billing restore failed: $e');
    }
  }

  /// Mở trang quản lý / huỷ đăng ký trên Google Play.
  static Future<void> manageSubscription() async {
    Analytics.manageSubscriptionTap();
    final sku = productIds[PlanService.plan];
    final uri = Uri.parse(
        'https://play.google.com/store/account/subscriptions?package=${AppConfig.androidPackage}${sku == null ? '' : '&sku=$sku'}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      switch (p.status) {
        case PurchaseStatus.pending:
          busy.value = true;
          lastOutcome.value = PurchaseOutcome.pending;
          Analytics.purchaseResult(_planOf(p.productID), 'pending');
        case PurchaseStatus.canceled:
          busy.value = false;
          lastOutcome.value = PurchaseOutcome.cancelled;
          Analytics.purchaseResult(_planOf(p.productID), 'cancelled');
        case PurchaseStatus.error:
          busy.value = false;
          lastOutcome.value = PurchaseOutcome.failed;
          Analytics.purchaseResult(_planOf(p.productID), 'failed');
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verify(p);
      }
      if (p.pendingCompletePurchase && p.status != PurchaseStatus.pending) {
        // Chỉ hoàn tất khi server đã xác minh (xem _verify); lỗi mạng thì để lần sau xử lý lại.
        if (_verified.remove(p.purchaseID ?? p.productID))
          await _iap.completePurchase(p);
      }
    }
  }

  static final Set<String> _verified = {};

  /// productId -> slug gói (basic/pro) cho analytics.
  static String _planOf(String productId) {
    for (final e in productIds.entries) {
      if (e.value == productId) return e.key;
    }
    return 'unknown';
  }

  static Future<void> _verify(PurchaseDetails p) async {
    final token = p.verificationData.serverVerificationData;
    try {
      final me = await Get.find<ApiClient>().verifyPurchase(p.productID, token);
      PlanService.applyMe(me);
      _current = p;
      _verified.add(p.purchaseID ?? p.productID);
      busy.value = false;
      lastOutcome.value = PurchaseOutcome.success;
      if (p.status == PurchaseStatus.purchased)
        Analytics.purchaseResult(_planOf(p.productID), 'success');
    } on ApiException catch (e) {
      busy.value = false;
      // Giao dịch hết hạn khi khôi phục là bình thường, không báo lỗi; còn lại cho người dùng biết.
      if (p.status == PurchaseStatus.purchased) {
        lastOutcome.value = PurchaseOutcome.failed;
        Analytics.purchaseResult(_planOf(p.productID), 'failed');
      }
      debugPrint('Billing verify rejected: ${e.code}');
    } catch (e) {
      busy.value = false;
      if (p.status == PurchaseStatus.purchased) {
        lastOutcome.value = PurchaseOutcome.failed;
        Analytics.purchaseResult(_planOf(p.productID), 'failed');
      }
      debugPrint('Billing verify error: $e');
    }
  }
}
