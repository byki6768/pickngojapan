import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_locale_controller.dart';
import '../layout/breakpoints.dart';
import '../models/event_filters.dart';
import '../models/event_summary.dart';
import '../models/event_taxonomy.dart';
import '../models/tokyo_area.dart';
import '../services/event_service.dart';
import '../theme/app_tokens.dart';
import 'event_detail_screen.dart';

class EventListScreen extends StatefulWidget {
  const EventListScreen({
    super.key,
    required this.t,
    required this.localeCode,
    required this.areas,
    required this.startDate,
    required this.endDate,
    required this.eventService,
    required this.participatoryOnly,
    required this.onGoToAnotherCity,
    required this.onPlanVisitSchedule,
    required this.onBackToMode,
    required this.localeController,
    this.interestQuery = '',
    this.categoryIds = const [],
  });

  final String Function(String key) t;
  final String localeCode;
  final List<TokyoArea> areas;
  final DateTime startDate;
  final DateTime endDate;
  final EventService eventService;
  final bool participatoryOnly;
  final VoidCallback onGoToAnotherCity;
  final VoidCallback onPlanVisitSchedule;
  final VoidCallback onBackToMode;
  final AppLocaleController localeController;
  final String interestQuery;
  final List<String> categoryIds;

  @override
  State<EventListScreen> createState() => _EventListScreenState();
}

class _EventListScreenState extends State<EventListScreen> {
  late Future<List<EventSummary>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant EventListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldCodes = oldWidget.areas.map((a) => a.code).join(',');
    final newCodes = widget.areas.map((a) => a.code).join(',');
    if (oldCodes != newCodes ||
        oldWidget.startDate != widget.startDate ||
        oldWidget.endDate != widget.endDate ||
        oldWidget.participatoryOnly != widget.participatoryOnly ||
        oldWidget.interestQuery != widget.interestQuery ||
        oldWidget.categoryIds.join() != widget.categoryIds.join()) {
      _future = _load();
    }
  }

  Future<List<EventSummary>> _load() async {
    final rows = await widget.eventService.searchWithinAreas(
      areaCodes: widget.areas.map((a) => a.code).toList(),
      startDate: widget.startDate,
      endDate: widget.endDate,
      onlyParticipatory: widget.participatoryOnly,
    );
    return EventFilters.apply(
      rows: rows,
      categoryIds: widget.categoryIds,
      interestQuery: widget.interestQuery,
    );
  }

  List<String> get _activeCategoryLabels {
    final allowed = EventFilters.resolveTaxonomyIds(widget.categoryIds);
    if (allowed.isEmpty) return const [];
    final labels = <String>{};
    for (final id in allowed) {
      labels.add(widget.t(EventTaxonomy.displayLabelKey(id)));
    }
    return labels.toList()..sort();
  }

  void _openDetail(EventSummary event) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EventDetailScreen(
          localeController: widget.localeController,
          event: event,
        ),
      ),
    );
  }

  Widget _actionButtons({required bool compact}) {
    final go = OutlinedButton(
      onPressed: widget.onGoToAnotherCity,
      child: Text(widget.t('goToAnotherCity')),
    );
    if (!widget.participatoryOnly) {
      return Align(
        alignment: Alignment.centerRight,
        child: compact ? go : SizedBox(width: 220, child: go),
      );
    }
    final plan = FilledButton(
      onPressed: widget.onPlanVisitSchedule,
      child: Text(widget.t('planVisitSchedule')),
    );
    if (compact) {
      return Row(
        children: [
          Expanded(child: plan),
          const SizedBox(width: 8),
          Expanded(child: go),
        ],
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        SizedBox(width: 200, child: plan),
        const SizedBox(width: 8),
        SizedBox(width: 200, child: go),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat.yMMMd(widget.localeCode);
    final kind = AppBreakpoints.ofContext(context);
    final compact = kind == AppLayoutKind.mobilePortrait;
    final hPad = kind == AppLayoutKind.desktop ? AppTokens.spaceXl : AppTokens.spaceMd;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: widget.t('backToMode'),
                    onPressed: widget.onBackToMode,
                    icon: const Icon(Icons.arrow_back),
                  ),
                  Expanded(
                    child: Text(
                      widget.participatoryOnly
                          ? widget.t('viewParticipatoryEvents')
                          : widget.t('viewAllEvents'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              Text(
                '${TokyoArea.formatNames(widget.areas, widget.localeCode)} · '
                '${dateFmt.format(widget.startDate)} → ${dateFmt.format(widget.endDate)} · 10km',
              ),
              if (_activeCategoryLabels.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Text(
                      '${widget.t('category')}:',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    for (final label in _activeCategoryLabels)
                      Chip(
                        label: Text(label, style: const TextStyle(fontSize: 11)),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ],
              if (widget.interestQuery.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '${widget.t('interestHint')}: ${widget.interestQuery.trim()}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 8),
              _actionButtons(compact: compact),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<EventSummary>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: Text('${widget.t('loadError')}: ${snapshot.error}'));
              }
              final events = snapshot.data ?? const <EventSummary>[];
              if (events.isEmpty) {
                return ListView(
                  padding: EdgeInsets.all(hPad),
                  children: [
                    Text(widget.t('noEventsYet')),
                    const SizedBox(height: 24),
                    _actionButtons(compact: compact),
                  ],
                );
              }
              return ListView.separated(
                padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 24),
                itemCount: events.length + 1,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  if (index == events.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: _actionButtons(compact: compact),
                    );
                  }
                  final event = events[index];
                  final km = event.distanceMeters == null
                      ? '-'
                      : (event.distanceMeters! / 1000).toStringAsFixed(1);
                  final catLabel = event.categoryId == null
                      ? null
                      : widget.t(EventTaxonomy.displayLabelKey(event.categoryId));
                  return ListTile(
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: kind == AppLayoutKind.mobileLandscape ? 8 : 0,
                      vertical: 4,
                    ),
                    title: Text(event.localizedTitle(widget.localeCode)),
                    subtitle: Text(
                      '${dateFmt.format(event.startDate)}'
                      '${event.venueNameJa == null ? '' : ' · ${event.venueNameJa}'}'
                      '${catLabel == null ? '' : ' · $catLabel'}'
                      ' · ${km}km',
                    ),
                    trailing: event.isParticipatory
                        ? Chip(
                            label: Text(widget.t('participatoryBadge')),
                            visualDensity: VisualDensity.compact,
                          )
                        : const Icon(Icons.chevron_right),
                    onTap: () => _openDetail(event),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
