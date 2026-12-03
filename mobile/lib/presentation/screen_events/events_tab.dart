import '../../tour/tour_anchor.dart';
import '../../tour/tour_steps.dart';
import '../../values/app_assets.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controller/event_controller.dart';
import '../../models/data_models/gift_event.dart';
import '../../utils/date_fmt.dart';
import '../../utils/money.dart';
import '../../values/app_colors.dart';
import '../../values/route_name.dart';
import '../common_components/components.dart';
import '../common_components/illustrations.dart';
import '../common_components/ui_kit.dart';
import 'event_actions.dart';

/// S11 - Danh sách sự kiện: tổng quan, lọc theo trạng thái, thẻ sự kiện, tạo mới.
class EventsTab extends StatefulWidget {
  const EventsTab({super.key});

  @override
  State<EventsTab> createState() => _EventsTabState();
}

class _EventsTabState extends State<EventsTab> {
  /// null = tất cả; còn lại lọc theo trạng thái diễn ra.
  EventPhase? _phase;

  @override
  Widget build(BuildContext context) {
    final c = Get.find<EventController>();
    return SafeArea(
      bottom: false,
      child: Obx(() {
        if (!c.loaded.value) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: LoadingSkeleton(height: 110, radius: 20),
          );
        }
        final now = DateTime.now();
        final all = c.events.toList();
        final stats = c.statsById;
        int count(EventPhase? p) => p == null
            ? all.length
            : all.where((e) => e.phaseOn(now) == p).length;
        final list = _phase == null
            ? all
            : all.where((e) => e.phaseOn(now) == _phase).toList();
        final totalVnd = all.fold<int>(0, (a, e) => a + (c.totals[e.id] ?? 0));
        final guests = all.fold<int>(0, (a, e) => a + (stats[e.id]?.guests ?? 0));

        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'events_title'.tr,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'events_subtitle'.tr,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const CalendarGiftArt(size: 104),
              ],
            ),
            const SizedBox(height: 12),
            TourAnchor(id: TourAnchors.eventsOverview, child: _overview(all.length, totalVnd, guests)),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip('events_all'.tr, count(null), null, Icons.grid_view_rounded),
                  _chip('phase_ongoing'.tr, count(EventPhase.ongoing),
                      EventPhase.ongoing, Icons.event_available_outlined),
                  _chip('phase_upcoming'.tr, count(EventPhase.upcoming),
                      EventPhase.upcoming, Icons.schedule_rounded),
                  if (count(EventPhase.ended) > 0)
                    _chip('phase_ended'.tr, count(EventPhase.ended),
                        EventPhase.ended, Icons.history_rounded),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (list.isEmpty)
              SizedBox(
                height: 240,
                child: EmptyState(
                  icon: Icons.event_note_rounded,
                  asset: AppAssets.emptyEvent,
                  title: 'events_empty_title'.tr,
                  message: 'events_empty_msg'.tr,
                ),
              ),
            for (final e in list) ...[
              _eventCard(c, e, now),
              const SizedBox(height: 12),
            ],
            TourAnchor(id: TourAnchors.eventsCreate, child: _createButton()),
            const SizedBox(height: 14),
            _tip(),
          ],
        );
      }),
    );
  }

  Widget _overview(int events, int totalVnd, int guests) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFA06BF3), Color(0xFF7B3FE4)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(22),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.25),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'events_overview'.tr,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _ov(Icons.event_note_rounded, '$events', 'events_count'.tr),
            _ov(Icons.savings_outlined, Money.format(totalVnd),
                'home_total'.tr, flex: 3),
            _ov(Icons.groups_rounded, '$guests', 'kpi_guests'.tr),
          ],
        ),
      ],
    ),
  );

  Widget _ov(IconData i, String v, String l, {int flex = 2}) => Expanded(
    flex: flex,
    child: Row(
      children: [
        Icon(i, color: Colors.white70, size: 22),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  v,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
              Text(
                l,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 11.5),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _chip(String label, int n, EventPhase? p, IconData icon) {
    final sel = _phase == p;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _phase = p),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: sel ? AppColors.primary : AppColors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: sel ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: sel ? Colors.white : AppColors.primary),
              const SizedBox(width: 6),
              Text(
                '$label ($n)',
                style: TextStyle(
                  color: sel ? Colors.white : AppColors.text,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _eventCard(EventController c, GiftEvent e, DateTime now) {
    final st = c.statsById[e.id];
    final ph = phaseStyle(e.phaseOn(now));
    final selected = c.active.value?.id == e.id;
    final place = (e.location ?? '').trim();
    Widget meta(IconData i, String t) => Flexible(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(i, size: 13, color: AppColors.textSecondary),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              t,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
    return GestureDetector(
      onTap: () => Get.toNamed(RouteName.eventDetail, arguments: {'id': e.id}),
      onLongPress: () => showEventMenu(c, e),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border.withValues(alpha: 0.7),
            width: selected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            EventThumb(type: e.type, size: selected ? 88 : 72),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        e.name,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      StatusPill(label: ph.label, color: ph.color, bg: ph.bg),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      meta(Icons.calendar_today_outlined, DateFmt.display(e.eventDate)),
                      if (place.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        meta(Icons.place_outlined, place),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.chip,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.mail_outline_rounded, size: 18, color: AppColors.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  Money.format(c.totals[e.id] ?? 0),
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              Text(
                                '${st?.envelopes ?? 0} ${'events_turns'.tr}',
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.groups_outlined, size: 18, color: AppColors.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${st?.guests ?? 0}',
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                              ),
                              Text(
                                'kpi_guests'.tr,
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _createButton() => GestureDetector(
    onTap: () => Get.toNamed(RouteName.eventEdit),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add_rounded, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            'event_create'.tr,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
          ),
        ],
      ),
    ),
  );

  Widget _tip() => GestureDetector(
    onTap: () => Get.toNamed(RouteName.eventEdit),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEBDDFF), Color(0xFFDCCBFB)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const Text('🎁', style: TextStyle(fontSize: 38)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'events_tip_title'.tr,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                Text(
                  'events_tip_msg'.tr,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    ),
  );
}
