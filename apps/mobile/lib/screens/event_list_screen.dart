import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/event_summary.dart';
import '../models/tokyo_area.dart';
import '../services/event_service.dart';
import 'event_detail_screen.dart';

class EventListScreen extends StatefulWidget {
  const EventListScreen({
    super.key,
    required this.t,
    required this.localeCode,
    required this.area,
    required this.startDate,
    required this.endDate,
    required this.eventService,
    required this.onGoToAnotherCity,
    required this.onPlanVisitSchedule,
  });

  final String Function(String key) t;
  final String localeCode;
  final TokyoArea area;
  final DateTime startDate;
  final DateTime endDate;
  final EventService eventService;
  final VoidCallback onGoToAnotherCity;
  final VoidCallback onPlanVisitSchedule;

  @override
  State<EventListScreen> createState() => _EventListScreenState();
}

class _EventListScreenState extends State<EventListScreen> {
  bool _participatoryOnly = false;
  late Future<List<EventSummary>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant EventListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.area.code != widget.area.code ||
        oldWidget.startDate != widget.startDate ||
        oldWidget.endDate != widget.endDate) {
      _future = _load();
    }
  }

  Future<List<EventSummary>> _load() {
    return widget.eventService.searchWithinRadius(
      areaCode: widget.area.code,
      startDate: widget.startDate,
      endDate: widget.endDate,
      onlyParticipatory: _participatoryOnly,
    );
  }

  void _reload({required bool participatoryOnly}) {
    setState(() {
      _participatoryOnly = participatoryOnly;
      _future = _load();
    });
  }

  void _openDetail(EventSummary event) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EventDetailScreen(
          t: widget.t,
          localeCode: widget.localeCode,
          event: event,
        ),
      ),
    );
  }

  Widget _actionButtons({required bool participatory}) {
    final go = OutlinedButton(
      onPressed: widget.onGoToAnotherCity,
      child: Text(widget.t('goToAnotherCity')),
    );
    final plan = FilledButton(
      onPressed: widget.onPlanVisitSchedule,
      child: Text(widget.t('planVisitSchedule')),
    );
    if (!participatory) {
      return Align(alignment: Alignment.centerRight, child: go);
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Expanded(child: plan),
        const SizedBox(width: 8),
        Expanded(child: go),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat.yMMMd(widget.localeCode);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.area.localizedName(widget.localeCode),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                '${dateFmt.format(widget.startDate)} → ${dateFmt.format(widget.endDate)} · 10km',
              ),
              const SizedBox(height: 8),
              _actionButtons(participatory: _participatoryOnly),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(widget.t('viewAllEvents')),
                    selected: !_participatoryOnly,
                    onSelected: (_) => _reload(participatoryOnly: false),
                  ),
                  ChoiceChip(
                    label: Text(widget.t('viewParticipatoryEvents')),
                    selected: _participatoryOnly,
                    onSelected: (_) => _reload(participatoryOnly: true),
                  ),
                ],
              ),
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
                  padding: const EdgeInsets.all(24),
                  children: [
                    Text(widget.t('noEventsYet')),
                    const SizedBox(height: 24),
                    _actionButtons(participatory: _participatoryOnly),
                  ],
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                itemCount: events.length + 1,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  if (index == events.length) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: _actionButtons(participatory: _participatoryOnly),
                    );
                  }
                  final event = events[index];
                  final km = event.distanceMeters == null
                      ? '-'
                      : (event.distanceMeters! / 1000).toStringAsFixed(1);
                  return ListTile(
                    title: Text(event.localizedTitle(widget.localeCode)),
                    subtitle: Text(
                      '${dateFmt.format(event.startDate)}'
                      '${event.venueNameJa == null ? '' : ' · ${event.venueNameJa}'}'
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
