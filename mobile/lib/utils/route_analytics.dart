import 'package:get/get.dart';

import 'analytics.dart';

/// Ghi `screen_view` cho mọi lần chuyển route có tên từ một chỗ duy nhất, thay vì gắn từng màn.
///
/// Gắn vào `GetMaterialApp.routingCallback` (xem `AppAds.onRoute`). GetX gọi callback nhiều lần cho một lần chuyển
/// màn nên lớp này loại trùng theo chuỗi route và bỏ qua bottom sheet / dialog (dùng lại route hiện tại).
/// Các tab trong shell không phải route nên được ghi riêng bằng `Analytics.tabView`.
class RouteAnalytics {
  RouteAnalytics._();

  static String? _lastLoggedRoute;

  static void onRouting(Routing? routing) {
    if (routing == null) return;
    if (routing.isBottomSheet == true || routing.isDialog == true) return;
    final route = routing.current;
    if (route.isEmpty || route == _lastLoggedRoute) return;
    _lastLoggedRoute = route;
    Analytics.screenView(route);
  }
}
