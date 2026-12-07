import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_locale_controller.dart';
import '../layout/breakpoints.dart';
import '../models/route_candidate.dart';
import '../models/tokyo_area.dart';
import '../theme/app_tokens.dart';
import '../widgets/hybrid_event_map.dart';
import '../widgets/language_menu.dart';
import '../widgets/lobby_home_button.dart';

enum _ScheduleKind { visit, lodging }

class _ScheduleItem {
  const _ScheduleItem.visit({
    required this.dayIndex,
    required this.order,
    required this.stop,
  })  : kind = _ScheduleKind.visit,
        lodging = null;

  const _ScheduleItem.lodging({
    required this.dayIndex,
    required this.order,
    required this.lodging,
  })  : kind = _ScheduleKind.lodging,
        stop = null;

  final _ScheduleKind kind;
  final int dayIndex;
  final int order;
  final RouteStop? stop;
  final LodgingOption? lodging;
}

/// Combined visit stops + lodging overnight into one schedule page.
class FullScheduleScreen extends StatelessWidget {
  const FullScheduleScreen({
    super.key,
    required this.localeController,
    required this.areas,
    required this.candidate,
    required this.selectedStops,
    required this.selectedLodging,
    required this.dateFmt,
  });

  final AppLocaleController localeController;
  final List<TokyoArea> areas;
  final RouteCandidate candidate;
  final List<RouteStop> selectedStops;
  final List<LodgingOption> selectedLodging;
  final DateFormat dateFmt;

  TokyoArea get primaryArea => areas.first;

  List<_ScheduleItem> _buildItems() {
    final visits = [...selectedStops]
      ..sort((a, b) {
        final byDay = a.dayIndex.compareTo(b.dayIndex);
        if (byDay != 0) return byDay;
        return a.orderInDay.compareTo(b.orderInDay);
      });

    final byDay = <int, List<RouteStop>>{};
    for (final s in visits) {
      byDay.putIfAbsent(s.dayIndex, () => []).add(s);
    }
    final dayIndexes = byDay.keys.toList()..sort();
    if (dayIndexes.isEmpty && selectedLodging.isNotEmpty) {
      return [
        for (var i = 0; i < selectedLodging.length; i++)
          _ScheduleItem.lodging(dayIndex: 0, order: i, lodging: selectedLodging[i]),
      ];
    }

    final items = <_ScheduleItem>[];
    for (var d = 0; d < dayIndexes.length; d++) {
      final day = dayIndexes[d];
      final dayStops = byDay[day]!;
      for (var i = 0; i < dayStops.length; i++) {
        items.add(_ScheduleItem.visit(dayIndex: day, order: i, stop: dayStops[i]));
      }
      // Overnight lodging after each day except the last (or always if single day).
      final attachLodging = selectedLodging.isNotEmpty &&
          (dayIndexes.length == 1 || d < dayIndexes.length - 1);
      if (attachLodging) {
        final lodging = selectedLodging[d % selectedLodging.length];
        items.add(
          _ScheduleItem.lodging(
            dayIndex: day,
            order: dayStops.length,
            lodging: lodging,
          ),
        );
      }
    }
    return items;
  }

  Future<void> _openUrl(BuildContext context, String? raw, String Function(String) t) async {
    if (raw == null || raw.isEmpty) return;
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('openUrlFailed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: localeController,
      builder: (context, _) {
        final t = localeController.t;
        final localeCode = localeController.code;
        final kind = AppBreakpoints.ofContext(context);
        final items = _buildItems();
        final mapStops = selectedStops;
        final mapLodging = selectedLodging;

        final list = items.isEmpty
            ? Center(child: Text(t('fullScheduleEmpty')))
            : ListView.separated(
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: items.length,
                separatorBuilder: (_, _) => Icon(
                  Icons.arrow_downward,
                  size: 14,
                  color: AppTokens.primary.withValues(alpha: 0.4),
                ),
                itemBuilder: (context, index) {
                  final item = items[index];
                  if (item.kind == _ScheduleKind.visit) {
                    final stop = item.stop!;
                    return Material(
                      color: AppTokens.surface,
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      child: ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 14,
                          backgroundColor: AppTokens.visitMarker,
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        title: Text(
                          stop.event.localizedTitle(localeCode),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${t('day')} ${stop.dayIndex + 1} · ${dateFmt.format(stop.event.startDate)}'
                          '${stop.event.venueNameJa == null ? '' : ' · ${stop.event.venueNameJa}'}',
                        ),
                        trailing: const Icon(Icons.event, size: 18),
                        onTap: () => _openUrl(context, stop.event.sourceUrl, t),
                      ),
                    );
                  }
                  final lodging = item.lodging!;
                  return Material(
                    color: AppTokens.brandBubble,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    child: ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 14,
                        backgroundColor: AppTokens.lodgingMarker,
                        child: Text(
                          'H',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      title: Text(
                        '${t('overnightStay')}: ${t(lodging.titleKey)} · ${lodging.areaLabel}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(lodging.guideNote),
                      trailing: const Icon(Icons.hotel, size: 18),
                      onTap: () => _openUrl(context, lodging.searchUrl, t),
                    ),
                  );
                },
              );

        final map = HybridEventMap(
          area: primaryArea,
          stops: mapStops,
          lodgingOptions: mapLodging,
          expand: kind != AppLayoutKind.mobilePortrait,
          height: 280,
        );

        final body = kind == AppLayoutKind.mobilePortrait
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t('fullScheduleHint'), style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Expanded(flex: 42, child: map),
                  const SizedBox(height: 8),
                  Expanded(flex: 58, child: list),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: kind == AppLayoutKind.desktop ? 60 : 55,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(t('routeMap'), style: Theme.of(context).textTheme.titleSmall),
                        const SizedBox(height: 4),
                        Expanded(child: map),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceMd),
                  Expanded(
                    flex: kind == AppLayoutKind.desktop ? 40 : 45,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          t('fullScheduleTitle'),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          t('fullScheduleHint'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        Expanded(child: list),
                      ],
                    ),
                  ),
                ],
              );

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leadingWidth: 96,
            leading: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                LobbyHomeButton(
                  tooltip: t('backToLobby'),
                  onPressed: () => LobbyNavigationScope.goHome(context),
                ),
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
            title: Text(t('fullScheduleTitle')),
            actions: [
              LanguageMenu(
                localeCode: localeCode,
                onSelected: localeController.setLocale,
              ),
            ],
          ),
          body: Padding(
            padding: EdgeInsets.all(
              kind == AppLayoutKind.mobilePortrait ? AppTokens.spaceMd : AppTokens.spaceLg,
            ),
            child: body,
          ),
        );
      },
    );
  }
}
