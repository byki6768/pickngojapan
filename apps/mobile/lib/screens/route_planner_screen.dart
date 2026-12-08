import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_locale_controller.dart';
import '../layout/breakpoints.dart';
import '../models/event_filters.dart';
import '../models/event_summary.dart';
import '../models/route_candidate.dart';
import '../models/tokyo_area.dart';
import '../services/auth_service.dart';
import '../services/event_service.dart';
import '../services/route_planner_service.dart';
import '../services/user_data_service.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_date_range_picker.dart';
import '../widgets/app_hud_actions.dart';
import '../widgets/hybrid_event_map.dart';
import '../widgets/language_menu.dart';
import '../widgets/lobby_home_button.dart';
import '../widgets/lodging_search_panel.dart';
import '../widgets/route_stop_itinerary.dart';
import 'full_schedule_screen.dart';
import 'my_page_screen.dart';

enum _CandidatePane { visits, lodging }

class RoutePlannerScreen extends StatefulWidget {
  const RoutePlannerScreen({
    super.key,
    required this.localeController,
    required this.areas,
    required this.initialStart,
    required this.initialEnd,
    required this.eventService,
    this.categoryIds = const [],
    this.interestQuery = '',
    this.authService,
    this.onSignOut,
  });

  final AppLocaleController localeController;
  final List<TokyoArea> areas;
  final DateTime initialStart;
  final DateTime initialEnd;
  final EventService eventService;
  final List<String> categoryIds;
  final String interestQuery;
  final AuthService? authService;
  final Future<void> Function()? onSignOut;

  TokyoArea get primaryArea => areas.first;

  @override
  State<RoutePlannerScreen> createState() => _RoutePlannerScreenState();
}

class _RoutePlannerScreenState extends State<RoutePlannerScreen> {
  late DateTimeRange _range;
  final _interestController = TextEditingController();
  bool _leaveInterestToAi = true;
  bool _leaveTransportToAi = true;
  TransportMode _transport = TransportMode.transit;
  bool _busy = false;
  String? _error;
  List<EventSummary> _pool = const [];
  final List<RouteCandidate> _candidates = [];
  int _selectedCandidate = 0;
  /// Soft-deleted stops per candidate index (for Restore).
  final Map<int, List<RouteStop>> _removedByCandidate = {};
  final Map<int, Set<String>> _selectedStopIdsByCandidate = {};
  final Map<int, Set<String>> _selectedLodgingIdsByCandidate = {};
  _CandidatePane _pane = _CandidatePane.visits;
  final _planner = RoutePlannerService();
  final _userData = UserDataService();

  @override
  void initState() {
    super.initState();
    _range = DateTimeRange(start: widget.initialStart, end: widget.initialEnd);
    _loadPool();
  }

  @override
  void dispose() {
    _interestController.dispose();
    super.dispose();
  }

  bool get _canLetsGo => !_busy && _candidates.length < RoutePlannerService.maxCandidates;

  Future<void> _loadPool() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final rows = await widget.eventService.searchWithinAreas(
        areaCodes: widget.areas.map((a) => a.code).toList(),
        startDate: _range.start,
        endDate: _range.end,
        onlyParticipatory: false,
      );
      final filtered = EventFilters.apply(
        rows: rows,
        categoryIds: widget.categoryIds,
        interestQuery: widget.interestQuery,
      );
      setState(() => _pool = filtered);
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
      final usedEventIds = {
        for (final c in _candidates)
          for (final s in c.stops) s.event.id,
      };
      final interest = _leaveInterestToAi ? '' : _interestController.text.trim();
      final transport = _leaveTransportToAi ? TransportMode.transit : _transport;
      final next = _planner.buildNextCandidate(
        pool: _pool,
        areas: widget.areas,
        startDate: _range.start,
        endDate: _range.end,
        alreadyUsed: used,
        transport: transport,
        interestQuery: interest,
        excludeEventIds: usedEventIds,
      );
      if (next == null) {
        setState(() => _error = widget.localeController.t('routeBuildFailed'));
        return;
      }
      setState(() {
        _candidates.add(next);
        _selectedCandidate = _candidates.length - 1;
      });
      try {
        await _userData.saveRouteCandidate(
          candidate: next,
          startDate: _range.start,
          endDate: _range.end,
        );
      } catch (_) {
        // Persistence must not block route planning UX.
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _themeLabel(RouteThemeProfile theme) {
    final t = widget.localeController.t;
    switch (theme) {
      case RouteThemeProfile.minimizeTravel:
        return t('themeMinimizeTravel');
      case RouteThemeProfile.interestFit:
        return t('themeInterestFit');
      case RouteThemeProfile.maximizeEvents:
        return t('themeMaximizeEvents');
      case RouteThemeProfile.leisurelyPace:
        return t('themeLeisurelyPace');
      case RouteThemeProfile.costEfficient:
        return t('themeCostEfficient');
    }
  }

  Set<String> _stopSelection(RouteCandidate candidate) =>
      _selectedStopIdsByCandidate[candidate.index] ?? {};

  Set<String> _lodgingSelection(RouteCandidate candidate) =>
      _selectedLodgingIdsByCandidate[candidate.index] ?? {};

  List<RouteStop> _stopsForDirections(RouteCandidate candidate) {
    final ordered = [...candidate.stops]
      ..sort((a, b) {
        final byDay = a.dayIndex.compareTo(b.dayIndex);
        if (byDay != 0) return byDay;
        return a.orderInDay.compareTo(b.orderInDay);
      });
    final selected = _stopSelection(candidate);
    final checked = selected.isEmpty
        ? ordered
        : ordered.where((s) => selected.contains(s.event.id)).toList();
    if (checked.isEmpty) return ordered;
    final firstDay = checked.first.dayIndex;
    final sameDay = checked.where((s) => s.dayIndex == firstDay).toList();
    return sameDay.isNotEmpty ? sameDay : checked;
  }

  Future<void> _openGoogleMaps(RouteCandidate candidate) async {
    final dayStops = _stopsForDirections(candidate);
    if (dayStops.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.localeController.t('noStopsLeft'))),
      );
      return;
    }
    final uri = RoutePlannerService.googleMapsDirectionsUrl(
      dayStops: dayStops,
      transport: candidate.transport,
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.localeController.t('openUrlFailed'))),
      );
    }
  }

  void _openFullSchedule(RouteCandidate candidate, DateFormat dateFmt) {
    final selectedIds = _stopSelection(candidate);
    final stops = selectedIds.isEmpty
        ? candidate.stops
        : candidate.stops.where((s) => selectedIds.contains(s.event.id)).toList();
    final lodgingIds = _lodgingSelection(candidate);
    final lodging = lodgingIds.isEmpty
        ? candidate.lodging.options
        : candidate.lodging.options.where((o) => lodgingIds.contains(o.id)).toList();
    if (stops.isEmpty && lodging.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.localeController.t('fullScheduleEmpty'))),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FullScheduleScreen(
          localeController: widget.localeController,
          areas: widget.areas,
          candidate: candidate,
          selectedStops: stops,
          selectedLodging: lodging,
          dateFmt: dateFmt,
        ),
      ),
    );
  }

  Widget _controls(String Function(String) t, DateFormat dateFmt) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t('routePlannerIntro')),
        const SizedBox(height: 8),
        Text(
          '${t('where')}: ${TokyoArea.formatNames(widget.areas, widget.localeController.code)}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        Text(
          '${t('selectedAreasCount')}: ${widget.areas.length} · pool ${_pool.length}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Text(t('when'), style: Theme.of(context).textTheme.titleMedium),
        OutlinedButton(
          onPressed: _busy
              ? null
              : () async {
                  final picked = await showAppDateRangePicker(
                    context: context,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                    initialDateRange: _range,
                  );
                  if (picked != null) {
                    setState(() {
                      _range = picked;
                      _candidates.clear();
                      _removedByCandidate.clear();
                      _selectedStopIdsByCandidate.clear();
                      _selectedLodgingIdsByCandidate.clear();
                      _selectedCandidate = 0;
                      _pane = _CandidatePane.visits;
                    });
                    await _loadPool();
                  }
                },
          child: Text('${dateFmt.format(_range.start)} → ${dateFmt.format(_range.end)}'),
        ),
        const SizedBox(height: 12),
        Text(t('whatInterest'), style: Theme.of(context).textTheme.titleMedium),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(t('leaveToAi')),
          value: _leaveInterestToAi,
          onChanged: (v) => setState(() => _leaveInterestToAi = v),
        ),
        if (!_leaveInterestToAi)
          TextField(
            controller: _interestController,
            decoration: InputDecoration(labelText: t('interestHint')),
          ),
        const SizedBox(height: 8),
        Text(t('howTransport'), style: Theme.of(context).textTheme.titleMedium),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(t('leaveToAi')),
          value: _leaveTransportToAi,
          onChanged: (v) => setState(() => _leaveTransportToAi = v),
        ),
        if (!_leaveTransportToAi)
          Wrap(
            spacing: 8,
            children: [
              for (final mode in TransportMode.values)
                ChoiceChip(
                  label: Text(t('transport_${mode.name}')),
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
                ? t('letsGo')
                : '${t('letsGo')} (${_candidates.length}/${RoutePlannerService.maxCandidates})',
          ),
        ),
        if (_candidates.length >= RoutePlannerService.maxCandidates)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(t('maxCandidatesReached')),
          ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
        if (_busy) ...[
          const SizedBox(height: 12),
          const Center(child: CircularProgressIndicator()),
        ],
      ],
    );
  }

  void _replaceCandidateStops(List<RouteStop> remaining, List<RouteStop> removed) {
    if (_candidates.isEmpty) return;
    final i = _selectedCandidate.clamp(0, _candidates.length - 1);
    final current = _candidates[i];
    setState(() {
      _candidates[i] = RouteCandidate(
        index: current.index,
        theme: current.theme,
        stops: remaining,
        lodging: current.lodging,
        transport: current.transport,
      );
      _removedByCandidate[current.index] = List<RouteStop>.from(removed);
    });
  }

  Widget _candidateBody(
    RouteCandidate candidate,
    DateFormat dateFmt,
    String Function(String) t,
    String localeCode,
    AppLayoutKind kind,
  ) {
    final lodgingOptions = candidate.lodging.options;
    final selectedLodgingIds = _lodgingSelection(candidate);
    final lodgingForMap = selectedLodgingIds.isEmpty
        ? lodgingOptions
        : lodgingOptions.where((o) => selectedLodgingIds.contains(o.id)).toList();

    // Phone landscape is short: page scroll (not a locked Expanded row) so
    // visit order can move vertically. Desktop keeps map | list side-by-side.
    final isPhone = kind != AppLayoutKind.desktop;
    final useShortLabels = isPhone;
    final mapHeight = kind == AppLayoutKind.mobileLandscape ? 160.0 : 220.0;
    final itinerary = RouteStopItinerary(
      key: ValueKey('itinerary-${candidate.index}'),
      stops: candidate.stops,
      removedStops: _removedByCandidate[candidate.index] ?? const [],
      localeCode: localeCode,
      t: t,
      dateFmt: dateFmt,
      onStopsChanged: _replaceCandidateStops,
      onSelectionChanged: (ids) {
        setState(() => _selectedStopIdsByCandidate[candidate.index] = ids);
      },
      shrinkWrap: isPhone,
    );

    final lodgingPanel = LodgingSearchPanel(
      key: ValueKey('lodging-${candidate.index}'),
      options: lodgingOptions,
      t: t,
      selectedIds: selectedLodgingIds,
      onSelectionChanged: (ids) {
        setState(() => _selectedLodgingIdsByCandidate[candidate.index] = ids);
      },
      shrinkWrap: isPhone,
    );

    final visitMap = HybridEventMap(
      area: widget.primaryArea,
      stops: candidate.stops,
      lodgingOptions: const [],
      expand: !isPhone,
      height: mapHeight,
      interactive: false,
    );

    final lodgingMap = HybridEventMap(
      area: widget.primaryArea,
      stops: const [],
      lodgingOptions: lodgingForMap.isEmpty ? lodgingOptions : lodgingForMap,
      expand: !isPhone,
      height: mapHeight,
      interactive: false,
      showVisitConnectors: false,
    );

    final map = _pane == _CandidatePane.visits ? visitMap : lodgingMap;
    final sidePanel = _pane == _CandidatePane.visits ? itinerary : lodgingPanel;
    final hint = _pane == _CandidatePane.visits
        ? t('hybridRouteHint')
        : t('lodgingHybridHint');

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _themeLabel(candidate.theme),
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        if (kind == AppLayoutKind.desktop)
          Text(hint, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 4),
        SegmentedButton<_CandidatePane>(
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          segments: [
            ButtonSegment(
              value: _CandidatePane.visits,
              label: Text(
                t(useShortLabels ? 'openGoogleMapsShort' : 'openGoogleMaps'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              icon: const Icon(Icons.directions, size: 16),
            ),
            ButtonSegment(
              value: _CandidatePane.lodging,
              label: Text(
                t(useShortLabels ? 'openLodgingSearchShort' : 'openLodgingSearch'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              icon: const Icon(Icons.hotel, size: 16),
            ),
          ],
          selected: {_pane},
          onSelectionChanged: (next) {
            if (next.isEmpty) return;
            setState(() => _pane = next.first);
          },
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            if (_pane == _CandidatePane.visits) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openGoogleMaps(candidate),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    minimumSize: const Size(0, 34),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                  ),
                  icon: const Icon(Icons.open_in_new, size: 13),
                  label: Text(
                    t(useShortLabels
                        ? 'openGoogleMapsExternalShort'
                        : 'openGoogleMapsExternal'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _openFullSchedule(candidate, dateFmt),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                ),
                icon: const Icon(Icons.calendar_month, size: 13),
                label: Text(
                  t(useShortLabels ? 'buildFullScheduleShort' : 'buildFullSchedule'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ],
    );

    if (isPhone) {
      // Column only — parent SingleChildScrollView owns scrolling.
      // Do not put FlutterMap inside a nested ListView (breaks scroll extent on web).
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          header,
          const SizedBox(height: 6),
          Text(t('routeMap'), style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          map,
          Text(
            t('centroidNote'),
            style: Theme.of(context).textTheme.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          sidePanel,
          const SizedBox(height: 24),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 62,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(t('routeMap'), style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 4),
                    Expanded(
                      child: HybridEventMap(
                        area: widget.primaryArea,
                        stops: _pane == _CandidatePane.visits
                            ? candidate.stops
                            : const [],
                        lodgingOptions: _pane == _CandidatePane.visits
                            ? const []
                            : (lodgingForMap.isEmpty
                                ? lodgingOptions
                                : lodgingForMap),
                        expand: true,
                        showVisitConnectors: _pane == _CandidatePane.visits,
                      ),
                    ),
                    Text(t('centroidNote'), style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.spaceMd),
              Expanded(flex: 38, child: sidePanel),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.localeController,
      builder: (context, _) {
        final t = widget.localeController.t;
        final localeCode = widget.localeController.code;
        final dateFmt = DateFormat.yMMMd(localeCode);
        final kind = AppBreakpoints.ofContext(context);
        final hasCandidates = _candidates.isNotEmpty;
        final selected = hasCandidates
            ? _candidates[_selectedCandidate.clamp(0, _candidates.length - 1)]
            : null;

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
            title: Text(t('routePlannerTitle')),
            actions: [
              if (widget.authService != null && widget.onSignOut != null)
                AppHudActions(
                  localeCode: localeCode,
                  onLocaleSelected: widget.localeController.setLocale,
                  myPageLabel: t('myPage'),
                  signOutTooltip: t('signOut'),
                  onMyPage: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MyPageScreen(
                          localeController: widget.localeController,
                          authService: widget.authService!,
                          onSignOut: widget.onSignOut!,
                        ),
                      ),
                    );
                  },
                  onSignOut: () async {
                    await widget.onSignOut!();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                )
              else
                LanguageMenu(
                  localeCode: localeCode,
                  onSelected: widget.localeController.setLocale,
                ),
            ],
          ),
          body: Padding(
            padding: EdgeInsets.all(
              kind == AppLayoutKind.mobilePortrait
                  ? AppTokens.spaceMd
                  : AppTokens.spaceLg,
            ),
            child: !hasCandidates
                ? SingleChildScrollView(child: _controls(t, dateFmt))
                : kind != AppLayoutKind.desktop
                    ? ScrollConfiguration(
                        behavior: ScrollConfiguration.of(context).copyWith(
                          physics: const AlwaysScrollableScrollPhysics(),
                          dragDevices: {
                            PointerDeviceKind.touch,
                            PointerDeviceKind.mouse,
                            PointerDeviceKind.trackpad,
                            PointerDeviceKind.stylus,
                          },
                        ),
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        children: [
                                          for (var i = 0;
                                              i < _candidates.length;
                                              i++) ...[
                                            if (i > 0) const SizedBox(width: 6),
                                            ChoiceChip(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              label: Text(
                                                '${t('candidate')} ${_candidates[i].index}',
                                              ),
                                              selected:
                                                  i == _selectedCandidate,
                                              onSelected: (_) => setState(
                                                () =>
                                                    _selectedCandidate = i,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      minimumSize: const Size(0, 36),
                                    ),
                                    onPressed: _canLetsGo ? _letsGo : null,
                                    child: Text(
                                      '${t('letsGo')} (${_candidates.length}/${RoutePlannerService.maxCandidates})',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                              if (_error != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    _error!,
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 8),
                              if (selected != null)
                                _candidateBody(
                                  selected,
                                  dateFmt,
                                  t,
                                  localeCode,
                                  kind,
                                ),
                            ],
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (var i = 0; i < _candidates.length; i++)
                                ChoiceChip(
                                  label: Text(
                                    '${t('candidate')} ${_candidates[i].index}',
                                  ),
                                  selected: i == _selectedCandidate,
                                  onSelected: (_) => setState(
                                    () => _selectedCandidate = i,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: _canLetsGo ? _letsGo : null,
                            child: Text(
                              '${t('letsGo')} (${_candidates.length}/${RoutePlannerService.maxCandidates})',
                            ),
                          ),
                          if (_error != null)
                            Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: selected == null
                                ? const SizedBox.shrink()
                                : _candidateBody(
                                    selected,
                                    dateFmt,
                                    t,
                                    localeCode,
                                    kind,
                                  ),
                          ),
                        ],
                      ),
          ),
        );
      },
    );
  }
}
