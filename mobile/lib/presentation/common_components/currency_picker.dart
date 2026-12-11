import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../configs/currency_config.dart';
import '../../utils/money.dart';
import '../../values/app_colors.dart';
import 'components.dart';
import 'sheet_limit.dart';

/// Hiển thị "VND (đ)" / "USD ($)" cho nút chọn tiền tệ.
String currencyLabel(String code) => '$code (${Money.symbolOf(code)})';

/// Mã quốc gia (ISO 3166) để vẽ cờ cho từng tiền; EUR dùng cờ EU.
const Map<String, String> _flagCountry = {
  'VND': 'VN',
  'USD': 'US',
  'EUR': 'EU',
  'KRW': 'KR',
  'JPY': 'JP',
  'CNY': 'CN',
  'TWD': 'TW',
  'HKD': 'HK',
  'IDR': 'ID',
  'SGD': 'SG',
  'MYR': 'MY',
  'THB': 'TH',
  'PHP': 'PH',
  'GBP': 'GB',
  'AUD': 'AU',
  'CAD': 'CA',
  'RUB': 'RU',
  'TRY': 'TR',
  'SAR': 'SA',
  'IRR': 'IR',
};

/// Nhóm "Phổ biến" ở đầu danh sách.
const List<String> _popular = ['VND', 'USD', 'EUR'];

/// Cờ dạng emoji (cặp ký tự vùng) từ mã quốc gia 2 chữ.
String currencyFlag(String code) {
  final cc = _flagCountry[code];
  if (cc == null) return '🏳️';
  return String.fromCharCodes(cc.codeUnits.map((u) => 0x1F1E6 + (u - 0x41)));
}

/// Tên tiền theo ngôn ngữ app (`cur_name_<MÃ>`); thiếu thì dùng mã.
String currencyName(String code) {
  final k = 'cur_name_$code';
  final t = k.tr;
  return t == k ? code : t;
}

/// Bottom sheet chọn tiền tệ (tìm kiếm, nhóm Phổ biến / Các đơn vị khác, nút Xác nhận).
/// Trả về mã đã chọn, null nếu đóng mà không xác nhận.
Future<String?> showCurrencyPicker({required String selected, String? title}) {
  return Get.bottomSheet<String>(
    SheetLimit(
      child: _CurrencySheet(
          selected: selected, title: title ?? 'currency_pick'.tr),
    ),
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
  );
}

class _CurrencySheet extends StatefulWidget {
  const _CurrencySheet({required this.selected, required this.title});
  final String selected;
  final String title;

  @override
  State<_CurrencySheet> createState() => _CurrencySheetState();
}

class _CurrencySheetState extends State<_CurrencySheet> {
  late String _sel = widget.selected;
  final TextEditingController _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  bool _match(String code, String q) =>
      code.toLowerCase().contains(q) ||
      currencyName(code).toLowerCase().contains(q);

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    final codes = [for (final c in CurrencyConfig.all) c.code];
    final searching = q.isNotEmpty;
    final found = [
      for (final c in codes)
        if (!searching || _match(c, q)) c
    ];
    final popular = [
      for (final c in _popular)
        if (codes.contains(c)) c
    ];
    final others = [
      for (final c in codes)
        if (!popular.contains(c)) c
    ];

    final children = <Widget>[];
    if (searching) {
      if (found.isEmpty) {
        children.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Center(
            child: Text('currency_no_result'.tr,
                style: TextStyle(color: AppColors.textSecondary)),
          ),
        ));
      }
      children.addAll(found.map(_row));
    } else {
      children
        ..add(_section('currency_popular'.tr))
        ..addAll(popular.map(_row))
        ..add(_section('currency_others'.tr))
        ..addAll(others.map(_row));
    }

    return Container(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                          fontSize: 21, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    tooltip: 'close'.tr,
                    onPressed: () => Get.back(),
                    icon: const Icon(Icons.close_rounded, size: 26),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
              child: TextField(
                controller: _q,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                onSubmitted: (_) =>
                    FocusManager.instance.primaryFocus?.unfocus(),
                decoration: InputDecoration(
                  hintText: 'currency_search_hint'.tr,
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: AppColors.chip,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                children: children,
              ),
            ),
            // Bàn phím mở: ẩn nút Xác nhận (không cho nó đi theo bàn phím); chọn dòng / bấm tìm sẽ đóng bàn phím.
            if (MediaQuery.of(context).viewInsets.bottom == 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  width: double
                      .infinity, // Column canh giữa nên nút phải được ép rộng hết hàng
                  child: PrimaryButton(
                    label: 'confirm'.tr,
                    onPressed: () => Get.back(result: _sel),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 14, 0, 8),
        child: Text(t,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      );

  Widget _row(String code) {
    final on = code == _sel;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: on ? AppColors.chip : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            setState(() => _sel = code);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: on
                      ? AppColors.primary.withValues(alpha: 0.25)
                      : AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: AppColors.chip, shape: BoxShape.circle),
                  child: Text(currencyFlag(code),
                      style: const TextStyle(fontSize: 26)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currencyName(code),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      Text(code,
                          style: TextStyle(
                              color: AppColors.textSecondary, fontSize: 13)),
                    ],
                  ),
                ),
                Text(
                  Money.symbolOf(code),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700),
                ),
                if (on) ...[
                  const SizedBox(width: 10),
                  Icon(Icons.check_rounded, color: AppColors.primary),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
