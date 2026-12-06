import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/event_summary.dart';
import '../models/route_candidate.dart';
import '../models/tokyo_area.dart';
import '../services/event_service.dart';
import '../services/route_planner_service.dart';
import '../widgets/hybrid_event_map.dart';

class RoutePlannerScreen extends StatefulWidget {
  const RoutePlannerScreen({
    super.key,
    required this.t,
    required this.localeCode,
    required this.area,
    required this.initialStart,
    required this.initialEnd,
    required this.eventService,
  });

  final String Function(String key) t;
  final String localeCode;
  final TokyoArea area;
  final DateTime initialStart;
  final DateTime initialEnd;
  final EventService eventService;

  @override
  State<RoutePlannerScreen> createState() => _RoutePlannerScreenState();
}

class _RoutePlannerScreenState extends State<RoutePlannerScreen>
    with SingleTickerProviderStateMixin {
  late DateTimeRange _range;
  final _interestController = TextEditingController();
  bool _leaveInterestToAi = true;
  bool _leaveTransportToAi = true;
  TransportMode _transport = TransportMode.transit;
  bool _busy = false;
  String? _error;
  List<EventSummary> _pool = const [];
  final List<RouteCandidate> _candidates = [];
  TabController? _tabs;
  final _planner = RoutePlannerService();

  @override
  void initState() {
    super.initState();
    _range = DateTimeRange(start: widget.initialStart, end: widget.initialEnd);
    _loadPool();
  }

  @override
  void dispose() {
    _interestController.dispose();
    _tabs?.dispose();
    super.dispose();
  }

  bool get _canLetsGo => !_busy && _candidates.length < RoutePlannerService.maxCandidates;

  Future<void> _loadPool() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final rows = await widget.eventService.searchWithinRadius(
        areaCode: widget.area.code,
        startDate: _range.start,
        endDate: _range.end,
        onlyParticipatory: false,
      );
      setState(() => _pool = rows);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _letsGo() async {
    if (!_canLetsGo) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_pool.isEmpty) await _loadPool();
      final used = _candidates.map((c) => c.theme).toList();
      final interest = _leaveInterestToAi ? '' : _interestController.text.trim();
      final transport = _leaveTransportToAi ? TransportMode.transit : _transport;
      final next = _planner.buildNextCandidate(
        pool: _pool,
        area: widget.area,
        startDate: _range.start,
        endDate: _range.end,
        alreadyUsed: used,
        transport: transport,
        interestQuery: interest,
      );
      if (next == null) {
        setState(() => _error = widget.t('routeBuildFailed'));
        return;
      }
      setState(() {
        _candidates.add(next);
        _tabs?.dispose();
        _tabs = TabController(length: _candidates.length, vsync: this);
        _tabs!.index = _candidates.length - 1;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _themeLabel(RouteThemeProfile theme) {
    switch (theme) {
      case RouteThemeProfile.minimizeTravel:
        return widget.t('themeMinimizeTravel');
      case RouteThemeProfile.interestFit:
        return widget.t('themeInterestFit');
      case RouteThemeProfile.maximizeEvents:
        return widget.t('themeMaximizeEvents');
      case RouteThemeProfile.leisurelyPace:
        return widget.t('themeLeisurelyPace');
      case RouteThemeProfile.costEfficient:
        return widget.t('themeCostEfficient');
    }
  }

  Future<void> _openGoogleMaps(RouteCandidate candidate) async {
    final firstDay = candidate.stops.where((s) => s.dayIndex == 0).toList();
    final stops = firstDay.isNotEmpty ? firstDay : candidate.stops;
    final uri = RoutePlannerService.googleMapsDirectionsUrl(
      dayStops: stops,
      transport: candidate.transport,
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.t('openUrlFailed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat.yMMMd(widget.localeCode);
    return Scaffold(
      appBar: AppBar(title: Text(widget.t('routePlannerTitle'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.t('routePlannerIntro')),
          const SizedBox(height: 12),
          Text(widget.t('when'), style: Theme.of(context).textTheme.titleMedium),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () async {
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                      initialDateRange: _range,
                    );
                    if (picked != null) {
                      setState(() {
                        _range = picked;
                        _candidates.clear();
                        _tabs?.dispose();
                        _tabs = null;
                      });
                      await _loadPool();
                    }
                  },
            child: Text('${dateFmt.format(_range.start)} → ${dateFmt.format(_range.end)}'),
          ),
          const SizedBox(height: 12),
          Text(widget.t('whatInterest'), style: Theme.of(context).textTheme.titleMedium),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(widget.t('leaveToAi')),
            value: _leaveInterestToAi,
            onChanged: (v) => setState(() => _leaveInterestToAi = v),
          ),
          if (!_leaveInterestToAi)
            TextField(
              controller: _interestController,
              decoration: InputDecoration(labelText: widget.t('interestHint')),
            ),
          const SizedBox(height: 8),
          Text(widget.t('howTransport'), style: Theme.of(context).textTheme.titleMedium),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(widget.t('leaveToAi')),
            value: _leaveTransportToAi,
            onChanged: (v) => setState(() => _leaveTransportToAi = v),
          ),
          if (!_leaveTransportToAi)
            Wrap(
              spacing: 8,
              children: [
                for (final mode in TransportMode.values)
                  ChoiceChip(
                    label: Text(widget.t('transport_${mode.name}')),
                    selected: _transport == mode,
                    onSelected: (_) => setState(() => _transport = mode),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _canLetsGo ? _letsGo : null,
            child: Text(
              _candidates.isEmpty
                  ? widget.t('letsGo')
                  : '${widget.t('letsGo')} (${_candidates.length}/${RoutePlannerService.maxCandidates})',
            ),
          ),
          if (_candidates.length >= RoutePlannerService.maxCandidates)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(widget.t('maxCandidatesReached')),
            ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          if (_busy) ...[
            const SizedBox(height: 12),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_candidates.isNotEmpty && _tabs != null) ...[
            const SizedBox(height: 16),
            TabBar(
              controller: _tabs,
              isScrollable: true,
              tabs: [
                for (final c in _candidates)
                  Tab(text: '${widget.t('candidate')} ${c.index}'),
              ],
            ),
            SizedBox(
              height: 520,
              child: TabBarView(
                controller: _tabs,
                children: [
                  for (final c in _candidates) _candidatePane(c, dateFmt),
                ],
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _canLetsGo ? _letsGo : null,
              child: Text(widget.t('letsGo')),
            ),
          ],
        ],
      ),
    );
  }

  Widget _candidatePane(RouteCandidate candidate, DateFormat dateFmt) {
    final byDay = <int, List<RouteStop>>{};
    for (final stop in candidate.stops) {
      byDay.putIfAbsent(stop.dayIndex, () => []).add(stop);
    }
    return ListView(
      padding: const EdgeInsets.only(top: 12),
      children: [
        Text(_themeLabel(candidate.theme), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        HybridEventMap(area: widget.area, stops: candidate.stops),
        const SizedBox(height: 8),
        Text(widget.t('centroidNote'), style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _openGoogleMaps(candidate),
          icon: const Icon(Icons.directions),
          label: Text(widget.t('openGoogleMaps')),
        ),
        const SizedBox(height: 12),
        Text(widget.t('lodgingGuide'), style: Theme.of(context).textTheme.titleSmall),
        Text(candidate.lodging.guideNote),
        TextButton(
          onPressed: () => launchUrl(
            Uri.parse(candidate.lodging.searchUrl),
            mode: LaunchMode.externalApplication,
          ),
          child: Text(widget.t('openLodgingSearch')),
        ),
        const Divider(),
        for (final entry in byDay.entries) ...[
          Text(
            '${widget.t('day')} ${entry.key + 1}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final stop in entry.value)
            ListTile(
              dense: true,
              leading: CircleAvatar(radius: 12, child: Text('${stop.orderInDay + 1}')),
              title: Text(stop.event.localizedTitle(widget.localeCode)),
              subtitle: Text(dateFmt.format(stop.event.startDate)),
            ),
        ],
      ],
    );
  }
}
