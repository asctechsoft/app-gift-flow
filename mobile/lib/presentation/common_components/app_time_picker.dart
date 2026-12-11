import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../values/app_colors.dart';

/// Chọn giờ dạng bottom sheet với hai bánh xe Giờ / Phút (24h), thay cho `showTimePicker`.
/// Trả về `null` nếu người dùng hủy.
Future<TimeOfDay?> showAppTimePicker({required BuildContext context, required TimeOfDay initialTime}) =>
    showModalBottomSheet<TimeOfDay>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _TimeSheet(initial: initialTime),
    );

class _TimeSheet extends StatefulWidget {
  const _TimeSheet({required this.initial});
  final TimeOfDay initial;

  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  late int _h = widget.initial.hour;
  late int _m = widget.initial.minute;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(4)),
            ),
          ),
          const SizedBox(height: 16),
          Text('time_pick_title'.tr, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.text)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _label('time_hour'.tr)),
              Expanded(child: _label('time_minute'.tr)),
            ],
          ),
          SizedBox(
            height: 190,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                Row(
                  children: [
                    Expanded(child: _Wheel(value: _h, count: 24, onChanged: (v) => _h = v)),
                    Text(':', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.primary)),
                    Expanded(child: _Wheel(value: _m, count: 60, onChanged: (v) => _m = v)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    side: const BorderSide(color: AppColors.primary, width: 1.4),
                    shape: const StadiumBorder(),
                  ),
                  child: Text('cancel'.tr,
                      style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800, fontSize: 16)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, TimeOfDay(hour: _h, minute: _m)),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    backgroundColor: AppColors.primary,
                    shape: const StadiumBorder(),
                  ),
                  child: Text('confirm'.tr,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _label(String t) => Center(
        child: Text(t, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primary)),
      );
}

class _Wheel extends StatefulWidget {
  const _Wheel({required this.count, required this.value, required this.onChanged});
  final int count;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  late final FixedExtentScrollController _ctl = FixedExtentScrollController(initialItem: widget.value);
  late int _sel = widget.value;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListWheelScrollView.useDelegate(
        controller: _ctl,
        itemExtent: 42,
        diameterRatio: 2.2,
        perspective: 0.003,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: (i) {
          HapticFeedback.selectionClick();
          final v = i % widget.count;
          setState(() => _sel = v);
          widget.onChanged(v);
        },
        childDelegate: ListWheelChildLoopingListDelegate(
          children: [
            for (var i = 0; i < widget.count; i++)
              Center(
                child: Text(
                  i.toString().padLeft(2, '0'),
                  style: TextStyle(
                    fontSize: i == _sel ? 30 : 22,
                    fontWeight: i == _sel ? FontWeight.w800 : FontWeight.w600,
                    color: i == _sel ? AppColors.primary : AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
      );
}
