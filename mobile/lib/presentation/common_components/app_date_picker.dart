import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../values/app_assets.dart';
import '../../values/app_colors.dart';
import 'app_dialog.dart';

/// Hộp chọn ngày kiểu mới (thay `showDatePicker`): giữ đủ tính năng — lịch theo tháng, chọn nhanh năm,
/// nhập tay bằng bút chì, giới hạn [firstDate]..[lastDate], nhãn/ngày theo ngôn ngữ đang dùng.
Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) =>
    showDialog<DateTime>(
      context: context,
      builder: (_) => _AppDatePickerDialog(initialDate: initialDate, firstDate: firstDate, lastDate: lastDate),
    );

class _AppDatePickerDialog extends StatefulWidget {
  const _AppDatePickerDialog({required this.initialDate, required this.firstDate, required this.lastDate});

  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;

  @override
  State<_AppDatePickerDialog> createState() => _AppDatePickerDialogState();
}

enum _Mode { calendar, year, input }

class _AppDatePickerDialogState extends State<_AppDatePickerDialog> {
  late final DateTime _first = DateUtils.dateOnly(widget.firstDate);
  late final DateTime _last = DateUtils.dateOnly(widget.lastDate);
  late DateTime _selected = _clamp(DateUtils.dateOnly(widget.initialDate));
  late DateTime _month = DateTime(_selected.year, _selected.month);
  _Mode _mode = _Mode.calendar;
  final TextEditingController _input = TextEditingController();
  String? _inputError;
  final ScrollController _yearScroll = ScrollController();

  DateTime _clamp(DateTime d) => d.isBefore(_first) ? _first : (d.isAfter(_last) ? _last : d);

  @override
  void dispose() {
    _input.dispose();
    _yearScroll.dispose();
    super.dispose();
  }

  bool _enabled(DateTime d) => !d.isBefore(_first) && !d.isAfter(_last);

  bool get _canPrev => DateTime(_month.year, _month.month).isAfter(DateTime(_first.year, _first.month));
  bool get _canNext => DateTime(_month.year, _month.month).isBefore(DateTime(_last.year, _last.month));

  void _go(int delta) => setState(() => _month = DateTime(_month.year, _month.month + delta));

  void _toggleInput(MaterialLocalizations ml) {
    setState(() {
      if (_mode == _Mode.input) {
        _mode = _Mode.calendar;
      } else {
        _input.text = ml.formatCompactDate(_selected);
        _inputError = null;
        _mode = _Mode.input;
      }
    });
  }

  void _confirm(MaterialLocalizations ml) {
    if (_mode == _Mode.input) {
      final d = ml.parseCompactDate(_input.text);
      if (d == null) {
        setState(() => _inputError = ml.invalidDateFormatLabel);
        return;
      }
      if (!_enabled(DateUtils.dateOnly(d))) {
        setState(() => _inputError = ml.dateOutOfRangeLabel);
        return;
      }
      Navigator.of(context).pop(DateUtils.dateOnly(d));
      return;
    }
    Navigator.of(context).pop(_selected);
  }

  @override
  Widget build(BuildContext context) {
    final ml = MaterialLocalizations.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.fromLTRB(20, 56, 20, 16),
      child: SingleChildScrollView(
        clipBehavior: Clip.none,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AppDialogCard(
              waveHeight: 78,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 42),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _header(ml),
                    const SizedBox(height: 14),
                    _datePill(ml),
                    const SizedBox(height: 12),
                    if (_mode != _Mode.input) ...[
                      _monthBar(ml),
                      const SizedBox(height: 8),
                    ],
                    SizedBox(height: _mode == _Mode.input ? null : 292, child: _body(ml)),
                    const SizedBox(height: 14),
                    DialogButtons(
                      cancelLabel: ml.cancelButtonLabel,
                      confirmLabel: ml.okButtonLabel,
                      onCancel: () => Navigator.of(context).pop(),
                      onConfirm: () => _confirm(ml),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: -30,
              left: 16,
              child: IgnorePointer(child: Image.asset(AppAssets.dialogCalendar, width: 78, fit: BoxFit.contain)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(MaterialLocalizations ml) => SizedBox(
        height: 42,
        child: Row(
          children: [
            const SizedBox(width: 78),
            Expanded(
              child: Text(
                ml.datePickerHelpText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.text),
              ),
            ),
            const DialogCloseButton(),
          ],
        ),
      );

  Widget _datePill(MaterialLocalizations ml) {
    final inputMode = _mode == _Mode.input;
    return Container(
      padding: EdgeInsets.fromLTRB(14, inputMode ? 6 : 12, 6, inputMode ? 6 : 12),
      decoration: BoxDecoration(
        color: AppColors.chip.withValues(alpha: AppColors.dark ? 0.7 : 0.55),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.calendar_today_outlined, color: AppColors.textSecondary, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: inputMode
                ? TextField(
                    controller: _input,
                    autofocus: true,
                    keyboardType: TextInputType.datetime,
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9/.\-]'))],
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.text),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      hintText: ml.dateHelpText,
                      errorText: _inputError,
                    ),
                    onSubmitted: (_) => _confirm(ml),
                  )
                : Text(
                    ml.formatMediumDate(_selected),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.text),
                  ),
          ),
          IconButton(
            tooltip: inputMode ? ml.calendarModeButtonLabel : ml.inputDateModeButtonLabel,
            icon: Icon(inputMode ? Icons.calendar_month_outlined : Icons.edit_outlined, color: AppColors.textSecondary),
            onPressed: () => _toggleInput(ml),
          ),
        ],
      ),
    );
  }

  Widget _navButton(IconData icon, bool enabled, VoidCallback onTap) => Material(
        color: Colors.transparent,
        child: Ink(
          width: 46,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.chip.withValues(alpha: enabled ? 0.7 : 0.3),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: enabled ? onTap : null,
            child: Icon(icon, color: enabled ? AppColors.text : AppColors.textSecondary.withValues(alpha: 0.4)),
          ),
        ),
      );

  Widget _monthBar(MaterialLocalizations ml) => Row(
        children: [
          _navButton(Icons.chevron_left_rounded, _canPrev && _mode == _Mode.calendar, () => _go(-1)),
          const SizedBox(width: 10),
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: Ink(
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.chip.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() {
                    _mode = _mode == _Mode.year ? _Mode.calendar : _Mode.year;
                    if (_mode == _Mode.year) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!_yearScroll.hasClients) return;
                        final row = (_month.year - _first.year) ~/ 3;
                        _yearScroll.jumpTo((row * 50.0 - 100).clamp(0, _yearScroll.position.maxScrollExtent));
                      });
                    }
                  }),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          ml.formatMonthYear(_month),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text),
                        ),
                      ),
                      Icon(_mode == _Mode.year ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded, color: AppColors.text),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          _navButton(Icons.chevron_right_rounded, _canNext && _mode == _Mode.calendar, () => _go(1)),
        ],
      );

  Widget _body(MaterialLocalizations ml) {
    switch (_mode) {
      case _Mode.input:
        return const SizedBox.shrink();
      case _Mode.year:
        return _yearGrid();
      case _Mode.calendar:
        return _calendar(ml);
    }
  }

  Widget _yearGrid() {
    final years = [for (var y = _first.year; y <= _last.year; y++) y];
    return GridView.builder(
      controller: _yearScroll,
      padding: const EdgeInsets.only(top: 4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisExtent: 46, mainAxisSpacing: 4, crossAxisSpacing: 8),
      itemCount: years.length,
      itemBuilder: (_, i) {
        final y = years[i];
        final sel = y == _month.year;
        return GestureDetector(
          onTap: () => setState(() {
            _month = DateTime(y, _month.month);
            _mode = _Mode.calendar;
          }),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              decoration: BoxDecoration(
                gradient: sel ? AppColors.primaryGradient : null,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$y',
                style: TextStyle(fontSize: 16, fontWeight: sel ? FontWeight.w800 : FontWeight.w500, color: sel ? Colors.white : AppColors.text),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _calendar(MaterialLocalizations ml) {
    final first = ml.firstDayOfWeekIndex;
    final lead = (_month.weekday % 7 - first + 7) % 7;
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    final today = DateUtils.dateOnly(DateTime.now());
    final rows = ((lead + days) / 7).ceil();
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(
                    ml.narrowWeekdays[(first + i) % 7],
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.text.withValues(alpha: 0.85)),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var r = 0; r < rows; r++)
          SizedBox(
            height: 44,
            child: Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(child: _cell(r * 7 + c - lead + 1, days, today)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _cell(int day, int days, DateTime today) {
    if (day < 1 || day > days) return const SizedBox.shrink();
    final d = DateTime(_month.year, _month.month, day);
    final enabled = _enabled(d);
    final sel = DateUtils.isSameDay(d, _selected);
    final isToday = DateUtils.isSameDay(d, today);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? () => setState(() => _selected = d) : null,
      child: Center(
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: sel ? AppColors.primaryGradient : null,
            shape: BoxShape.circle,
            border: !sel && isToday ? Border.all(color: AppColors.primary, width: 1.4) : null,
          ),
          child: Text(
            '$day',
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: sel ? FontWeight.w800 : FontWeight.w500,
              color: sel ? Colors.white : (enabled ? AppColors.text : AppColors.textSecondary.withValues(alpha: 0.4)),
            ),
          ),
        ),
      ),
    );
  }
}
