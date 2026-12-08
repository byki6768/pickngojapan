import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_locale_controller.dart';
import '../layout/breakpoints.dart';
import '../layout/responsive_page.dart';
import '../models/ai_pick_prefs.dart';
import '../models/event_filters.dart';
import '../models/route_candidate.dart';
import '../models/tokyo_area.dart';
import '../services/area_service.dart';
import '../services/auth_service.dart';
import '../services/event_service.dart';
import '../services/route_planner_service.dart';
import '../services/user_data_service.dart';
import '../theme/app_tokens.dart';
import '../widgets/app_hud_actions.dart';
import '../widgets/hybrid_event_map.dart';
import '../widgets/language_menu.dart';
import '../widgets/lobby_home_button.dart';
import '../widgets/lodging_search_panel.dart';
import '../widgets/route_stop_itinerary.dart';
import 'my_page_screen.dart';
import 'route_planner_screen.dart';

enum _AiCandidatePane { visits, lodging }

enum _AiStep { prefs, city, cards, itinerary }

/// AI Pick-N-Go Tokyo 4-screen funnel (plan: docs/ai_pickngo_tokyo/).
class AiPickFlowScreen extends StatefulWidget {
  const AiPickFlowScreen({
    super.key,
    required this.localeController,
    required this.areaService,
    required this.eventService,
    required this.onExitToLobby,
    this.authService,
    this.onSignOut,
  });

  final AppLocaleController localeController;
  final AreaService areaService;
  final EventService eventService;
  final VoidCallback onExitToLobby;
  final AuthService? authService;
  final Future<void> Function()? onSignOut;

  @override
  State<AiPickFlowScreen> createState() => _AiPickFlowScreenState();
}

class _AiPickFlowScreenState extends State<AiPickFlowScreen> {
  _AiStep _step = _AiStep.prefs;
  AiPickPrefs _prefs = const AiPickPrefs();
  List<TokyoArea> _allAreas = const [];
  List<TokyoArea> _selectedAreas = const [];
  List<RouteCandidate> _cards = const [];
  RouteCandidate? _selectedCard;
  String? _error;
  bool _loadingAreas = true;
  bool _loadingCards = false;

  String Function(String) get t => widget.localeController.t;
  String get localeCode => widget.localeController.code;

  @override
  void initState() {
    super.initState();
    _loadAreas();
  }

  Future<void> _loadAreas() async {
    try {
      final areas = await widget.areaService.fetchAreas();
      if (!mounted) return;
      setState(() {
        _allAreas = areas;
        _loadingAreas = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingAreas = false;
        _error = '${t('loadError')}: $e';
      });
    }
  }

  void _goBack() {
    setState(() {
      _error = null;
      switch (_step) {
        case _AiStep.prefs:
          widget.onExitToLobby();
        case _AiStep.city:
          _step = _AiStep.prefs;
        case _AiStep.cards:
          _step = _AiStep.city;
          _cards = const [];
          _selectedCard = null;
        case _AiStep.itinerary:
          _step = _AiStep.cards;
      }
    });
  }

  Future<void> _onPrefsContinue() async {
    setState(() {
      _step = _AiStep.city;
      _error = null;
    });
  }

  Future<void> _onCityContinue(List<TokyoArea> areas) async {
    if (areas.isEmpty) {
      setState(() => _error = t('selectAreaFirst'));
      return;
    }
    setState(() {
      _selectedAreas = areas;
      _loadingCards = true;
      _error = null;
      _step = _AiStep.cards;
    });
    try {
      final range = _prefs.resolveDateRange();
      final pool = await widget.eventService.searchWithinAreas(
        areaCodes: areas.map((a) => a.code).toList(),
        startDate: range.start,
        endDate: range.end,
      );
      final categories = _prefs.resolveCategoryIds().toSet();
      final filtered = EventFilters.apply(
        rows: pool,
        categoryIds: categories.toList(),
        interestQuery: '',
      );
      final planner = RoutePlannerService();
      // Prefer unfiltered pool when category gate leaves too few distinct titles
      // (foodie/shopping often collapses to 1–4 rows and used to duplicate leads).
      final primaryPool = filtered.isNotEmpty ? filtered : pool;
      final distinctTitles = primaryPool.map((e) => e.titleJa.trim()).toSet();
      final cardPool = distinctTitles.length >= 3
          ? primaryPool
          : (pool.length > primaryPool.length ? pool : primaryPool);
      final cards = planner.buildDiverseThemeCandidates(
        pool: cardPool,
        areas: areas,
        startDate: range.start,
        endDate: range.end,
        transport: TransportMode.transit,
        interestQuery: t(_prefs.vibeL10nKey()),
        count: 3,
      );
      try {
        await UserDataService().recordSearch(
          areas: areas,
          startDate: range.start,
          endDate: range.end,
          interestQuery: t(_prefs.vibeL10nKey()),
          categoryIds: _prefs.resolveCategoryIds(),
          source: 'ai',
          localeCode: widget.localeController.code,
        );
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _cards = cards;
        _loadingCards = false;
        if (cards.isEmpty) {
          _error = t('aiNoPlans');
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingCards = false;
        _error = '${t('loadError')}: $e';
      });
    }
  }

  Future<void> _openMaps(RouteCandidate candidate) async {
    final uri = RoutePlannerService.googleMapsDirectionsUrl(
      dayStops: candidate.stops,
      transport: candidate.transport,
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('openUrlFailed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.localeController,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppTokens.aiCream,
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
                  onPressed: _goBack,
                ),
              ],
            ),
            title: Text(t('lobbyAiPickNGo')),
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
                  },
                )
              else
                LanguageMenu(
                  localeCode: localeCode,
                  onSelected: widget.localeController.setLocale,
                ),
            ],
          ),
          body: _AiBackdrop(
            step: _step,
            child: switch (_step) {
              _AiStep.prefs => _PrefsStep(
                  t: t,
                  prefs: _prefs,
                  onChanged: (p) => setState(() => _prefs = p),
                  onContinue: _onPrefsContinue,
                ),
              _AiStep.city => _loadingAreas
                  ? const Center(child: CircularProgressIndicator())
                  : _CityStep(
                      t: t,
                      localeCode: localeCode,
                      areas: _allAreas,
                      error: _error,
                      onContinue: _onCityContinue,
                    ),
              _AiStep.cards => _CardsStep(
                  t: t,
                  localeCode: localeCode,
                  loading: _loadingCards,
                  cards: _cards,
                  prefs: _prefs,
                  error: _error,
                  onSelect: (c) {
                    setState(() {
                      _selectedCard = c;
                      _step = _AiStep.itinerary;
                    });
                    final range = _prefs.resolveDateRange();
                    () async {
                      try {
                        await UserDataService().saveRouteCandidate(
                          candidate: c,
                          startDate: range.start,
                          endDate: range.end,
                        );
                      } catch (_) {}
                    }();
                  },
                ),
              _AiStep.itinerary => _selectedCard == null
                  ? Center(child: Text(t('aiNoPlans')))
                  : _ItineraryStep(
                      t: t,
                      localeCode: localeCode,
                      areas: _selectedAreas,
                      candidate: _selectedCard!,
                      prefs: _prefs,
                      onGoNow: () => _openMaps(_selectedCard!),
                      onPlanSchedule: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => RoutePlannerScreen(
                              localeController: widget.localeController,
                              areas: _selectedAreas,
                              initialStart: _prefs.resolveDateRange().start,
                              initialEnd: _prefs.resolveDateRange().end,
                              eventService: widget.eventService,
                              categoryIds: _prefs.resolveCategoryIds(),
                              interestQuery: t(_prefs.vibeL10nKey()),
                              authService: widget.authService,
                              onSignOut: widget.onSignOut,
                            ),
                          ),
                        );
                      },
                    ),
            },
          ),
        );
      },
    );
  }
}

class _PrefsStep extends StatelessWidget {
  const _PrefsStep({
    required this.t,
    required this.prefs,
    required this.onChanged,
    required this.onContinue,
  });

  final String Function(String) t;
  final AiPickPrefs prefs;
  final ValueChanged<AiPickPrefs> onChanged;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    // Must not scroll the outer page: Expanded needs a bounded height.
    return ResponsivePage(
      scrollable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AiStageHeader(
            stepNumber: 1,
            title: t('aiPrefsHeadline'),
            subtitle: t('aiPrefsSubhead'),
            alignCenter: true,
          ),
          const SizedBox(height: AppTokens.spaceLg),
          Expanded(
            child: _AiGlassPanel(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                border: Border.all(color: AppTokens.ink, width: 1.5),
              ),
              child: ListView(
                padding: const EdgeInsets.all(AppTokens.spaceMd),
                children: [
                  _rowTitle(context, t('aiWhoTitle')),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final w in AiPickWho.values)
                        _PrefPill(
                          label: t(AiPickPrefs(who: w).whoL10nKey()),
                          selected: prefs.who == w,
                          accent: w == AiPickWho.couple
                              ? AppTokens.aiOrange
                              : AppTokens.aiTeal,
                          onTap: () => onChanged(prefs.copyWith(who: w)),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  _rowTitle(context, t('aiDurationTitle')),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final d in AiPickDuration.values)
                        _PrefPill(
                          label: t(AiPickPrefs(duration: d).durationL10nKey()),
                          selected: prefs.duration == d,
                          accent: d == AiPickDuration.dayTrip
                              ? AppTokens.aiOrange
                              : AppTokens.aiTeal,
                          onTap: () => onChanged(prefs.copyWith(duration: d)),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  _rowTitle(context, t('aiVibeTitle')),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final v in AiPickVibe.values)
                        _PrefPill(
                          label: t(AiPickPrefs(vibe: v).vibeL10nKey()),
                          selected: prefs.vibe == v,
                          accent: v == AiPickVibe.foodie
                              ? AppTokens.aiOrange
                              : AppTokens.aiTeal,
                          onTap: () => onChanged(prefs.copyWith(vibe: v)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTokens.aiOrange,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 52),
              side: const BorderSide(color: AppTokens.ink, width: 2),
            ),
            onPressed: onContinue,
            child: Text(t('aiThreeSecondCta')),
          ),
        ],
      ),
    );
  }

  Widget _rowTitle(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _PrefPill extends StatelessWidget {
  const _PrefPill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? accent : AppTokens.aiCream,
      borderRadius: BorderRadius.circular(AppTokens.radiusXl),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusXl),
            border: Border.all(color: AppTokens.ink, width: selected ? 2 : 1.2),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppTokens.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _CityStep extends StatefulWidget {
  const _CityStep({
    required this.t,
    required this.localeCode,
    required this.areas,
    required this.onContinue,
    this.error,
  });

  final String Function(String) t;
  final String localeCode;
  final List<TokyoArea> areas;
  final Future<void> Function(List<TokyoArea> areas) onContinue;
  final String? error;

  @override
  State<_CityStep> createState() => _CityStepState();
}

class _CityStepState extends State<_CityStep> {
  AreaPickerScope _scope = AreaPickerScope.all;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _applyScope(AreaPickerScope.tokyoAll);
  }

  void _applyScope(AreaPickerScope scope) {
    setState(() {
      _scope = scope;
      _selected
        ..clear()
        ..addAll(scope.matchingAreas(widget.areas).map((a) => a.code));
    });
  }

  List<TokyoArea> get _pills => _scope
      .matchingAreas(widget.areas)
      .where((a) => a.pickerVisible)
      .toList()
    ..sort(
      (a, b) => a
          .localizedName(widget.localeCode)
          .compareTo(b.localizedName(widget.localeCode)),
    );

  @override
  Widget build(BuildContext context) {
    return ResponsivePage(
      scrollable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AiStageHeader(
            stepNumber: 2,
            title: widget.t('aiCityHeadline'),
            subtitle: widget.t('kantoAreasHint'),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in const [
                AreaPickerScope.all,
                AreaPickerScope.tokyoAll,
                AreaPickerScope.kanagawaCities,
                AreaPickerScope.chibaCities,
                AreaPickerScope.saitamaCities,
              ])
                ChoiceChip(
                  label: Text(widget.t(s.l10nKey)),
                  selected: _scope == s,
                  onSelected: (_) => _applyScope(s),
                ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceSm),
          if (widget.error != null)
            Text(widget.error!, style: const TextStyle(color: AppTokens.error)),
          Expanded(
            child: _AiGlassPanel(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                border: Border.all(color: const Color(0xFF9AA6AD)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(10),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final area in _pills)
                      _CityPill(
                        label: area.localizedName(widget.localeCode),
                        selected: _selected.contains(area.code),
                        onTap: () => setState(() {
                          if (_selected.contains(area.code)) {
                            _selected.remove(area.code);
                          } else {
                            _selected.add(area.code);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTokens.aiOrange,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 52),
              side: const BorderSide(color: AppTokens.ink, width: 2),
            ),
            onPressed: () {
              final chosen = widget.areas
                  .where((a) => _selected.contains(a.code))
                  .toList();
              widget.onContinue(chosen);
            },
            child: Text(widget.t('aiCityNext')),
          ),
        ],
      ),
    );
  }
}

class _CityPill extends StatelessWidget {
  const _CityPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTokens.aiOrange : Colors.white,
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(
              color: selected ? AppTokens.aiOrange : const Color(0xFFBDC4CA),
              width: selected ? 2 : 1,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              color: selected ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }
}

class _CardsStep extends StatelessWidget {
  const _CardsStep({
    required this.t,
    required this.localeCode,
    required this.loading,
    required this.cards,
    required this.prefs,
    required this.onSelect,
    this.error,
  });

  final String Function(String) t;
  final String localeCode;
  final bool loading;
  final List<RouteCandidate> cards;
  final AiPickPrefs prefs;
  final ValueChanged<RouteCandidate> onSelect;
  final String? error;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final kind = AppBreakpoints.ofContext(context);
    final desktopCardWidth = kind == AppLayoutKind.desktop ? 320.0 : 280.0;
    return ResponsivePage(
      scrollable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AiStageHeader(
            stepNumber: 3,
            title: t('aiCardsHeadline'),
            subtitle: '${t(prefs.durationL10nKey())} · ${prefs.vibeTag()}',
          ),
          if (error != null) ...[
            const SizedBox(height: AppTokens.spaceSm),
            Text(error!, style: const TextStyle(color: AppTokens.error)),
          ],
          const SizedBox(height: AppTokens.spaceMd),
          Expanded(
            child: cards.isEmpty
                ? Center(
                    child: Text(
                      error ?? t('aiNoPlans'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTokens.error),
                    ),
                  )
                : kind == AppLayoutKind.mobilePortrait
                    ? ListView.separated(
                        itemCount: cards.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppTokens.spaceMd),
                        itemBuilder: (context, i) => _PlanCard(
                          t: t,
                          localeCode: localeCode,
                          candidate: cards[i],
                          vibeTag: prefs.vibeTag(),
                          onDetails: () => onSelect(cards[i]),
                        ),
                      )
                    : Center(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0; i < cards.length; i++) ...[
                                if (i > 0)
                                  const SizedBox(width: AppTokens.spaceMd),
                                SizedBox(
                                  width: desktopCardWidth,
                                  child: _PlanCard(
                                    t: t,
                                    localeCode: localeCode,
                                    candidate: cards[i],
                                    vibeTag: prefs.vibeTag(),
                                    onDetails: () => onSelect(cards[i]),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.t,
    required this.localeCode,
    required this.candidate,
    required this.vibeTag,
    required this.onDetails,
  });

  final String Function(String) t;
  final String localeCode;
  final RouteCandidate candidate;
  final String vibeTag;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final lead = candidate.stops.isEmpty
        ? t('candidate')
        : candidate.stops.first.event.localizedTitle(localeCode);
    final previewStops = candidate.stops.length <= 1
        ? const <RouteStop>[]
        : candidate.stops.skip(1).take(2).toList();
    final frame = switch (candidate.theme) {
      RouteThemeProfile.minimizeTravel => AppTokens.aiTeal,
      RouteThemeProfile.interestFit => AppTokens.aiOrange,
      _ => AppTokens.aiCream,
    };
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
      child: Container(
        padding: const EdgeInsets.all(AppTokens.spaceMd),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(color: frame, width: 3),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              lead,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            if (previewStops.isNotEmpty) ...[
              const SizedBox(height: 6),
              for (final stop in previewStops)
                Text(
                  '· ${stop.event.localizedTitle(localeCode)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                _Tag(vibeTag),
                _Tag('#${candidate.stops.length}'),
                _Tag(t(_themeKey(candidate.theme))),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${t('visitOrder')}: ${candidate.stops.length}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            // No Spacer: ListView (portrait) gives unbounded height and Spacer
            // would zero-out / blank the whole cards row.
            const SizedBox(height: AppTokens.spaceMd),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTokens.aiOrange,
                foregroundColor: Colors.white,
                side: const BorderSide(color: AppTokens.ink, width: 1.5),
              ),
              onPressed: onDetails,
              child: Text(t('aiViewDetails')),
            ),
          ],
        ),
      ),
    );
  }

  String _themeKey(RouteThemeProfile theme) => switch (theme) {
        RouteThemeProfile.minimizeTravel => 'themeMinimizeTravel',
        RouteThemeProfile.interestFit => 'themeInterestFit',
        RouteThemeProfile.maximizeEvents => 'themeMaximizeEvents',
        RouteThemeProfile.leisurelyPace => 'themeLeisurelyPace',
        RouteThemeProfile.costEfficient => 'themeCostEfficient',
      };
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTokens.aiTeal,
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ItineraryStep extends StatefulWidget {
  const _ItineraryStep({
    required this.t,
    required this.localeCode,
    required this.areas,
    required this.candidate,
    required this.prefs,
    required this.onGoNow,
    required this.onPlanSchedule,
  });

  final String Function(String) t;
  final String localeCode;
  final List<TokyoArea> areas;
  final RouteCandidate candidate;
  final AiPickPrefs prefs;
  final VoidCallback onGoNow;
  final VoidCallback onPlanSchedule;

  @override
  State<_ItineraryStep> createState() => _ItineraryStepState();
}

class _ItineraryStepState extends State<_ItineraryStep> {
  late List<RouteStop> _stops;
  List<RouteStop> _removedStops = const [];
  Set<String> _selectedLodgingIds = {};
  _AiCandidatePane _pane = _AiCandidatePane.visits;

  @override
  void initState() {
    super.initState();
    _stops = List<RouteStop>.from(widget.candidate.stops);
  }

  @override
  void didUpdateWidget(covariant _ItineraryStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.candidate, widget.candidate)) {
      _stops = List<RouteStop>.from(widget.candidate.stops);
      _removedStops = const [];
      _selectedLodgingIds = {};
      _pane = _AiCandidatePane.visits;
    }
  }

  void _onStopsChanged(List<RouteStop> remaining, List<RouteStop> removed) {
    setState(() {
      _stops = remaining;
      _removedStops = removed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final localeCode = widget.localeCode;
    final dateFmt = DateFormat.yMMMd(localeCode);
    final title = _stops.isEmpty
        ? t('routePlannerTitle')
        : _stops.first.event.localizedTitle(localeCode);
    final kind = AppBreakpoints.ofContext(context);
    final isPhone = kind != AppLayoutKind.desktop;
    final mapHeight = kind == AppLayoutKind.mobileLandscape ? 160.0 : 220.0;
    final mapFlex = 62;
    final listFlex = 38;
    final lodgingOptions = widget.candidate.lodging.options;
    final lodgingForMap = _selectedLodgingIds.isEmpty
        ? lodgingOptions
        : lodgingOptions
            .where((o) => _selectedLodgingIds.contains(o.id))
            .toList();

    final visitMap = HybridEventMap(
      area: widget.areas.first,
      stops: _stops,
      lodgingOptions: const [],
      expand: !isPhone,
      height: mapHeight,
      interactive: false,
    );
    final lodgingMap = HybridEventMap(
      area: widget.areas.first,
      stops: const [],
      lodgingOptions: lodgingForMap.isEmpty ? lodgingOptions : lodgingForMap,
      expand: !isPhone,
      height: mapHeight,
      interactive: false,
      showVisitConnectors: false,
    );
    final map = _pane == _AiCandidatePane.visits ? visitMap : lodgingMap;

    final itinerary = RouteStopItinerary(
      key: const ValueKey('ai-itinerary'),
      stops: _stops,
      removedStops: _removedStops,
      localeCode: localeCode,
      t: t,
      dateFmt: dateFmt,
      onStopsChanged: _onStopsChanged,
      shrinkWrap: isPhone,
    );
    final lodgingPanel = LodgingSearchPanel(
      key: const ValueKey('ai-lodging'),
      options: lodgingOptions,
      t: t,
      selectedIds: _selectedLodgingIds,
      onSelectionChanged: (ids) {
        setState(() => _selectedLodgingIds = ids);
      },
      shrinkWrap: isPhone,
    );
    final sidePanel =
        _pane == _AiCandidatePane.visits ? itinerary : lodgingPanel;

    final compactActions = _ItineraryActionRow(
      t: t,
      showMapsExternal: _pane == _AiCandidatePane.visits,
      onOpenMaps: widget.onGoNow,
      onPlanSchedule: widget.onPlanSchedule,
      onGoNow: widget.onGoNow,
    );

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AiStageHeader(
          stepNumber: 4,
          title: title,
          subtitle:
              '${t(widget.prefs.durationL10nKey())} · ${widget.prefs.vibeTag()}',
          compact: true,
        ),
        const SizedBox(height: 4),
        SegmentedButton<_AiCandidatePane>(
          style: const ButtonStyle(
            visualDensity: VisualDensity.compact,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          segments: [
            ButtonSegment(
              value: _AiCandidatePane.visits,
              label: Text(
                t('openGoogleMapsShort'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              icon: const Icon(Icons.directions, size: 16),
            ),
            ButtonSegment(
              value: _AiCandidatePane.lodging,
              label: Text(
                t('openLodgingSearchShort'),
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
        compactActions,
      ],
    );

    if (isPhone) {
      return ResponsivePage(
        scrollable: true,
        child: Column(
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
        ),
      );
    }

    return ResponsivePage(
      scrollable: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 6),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: mapFlex,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        t('routeMap'),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Expanded(
                        child: HybridEventMap(
                          area: widget.areas.first,
                          stops: _pane == _AiCandidatePane.visits
                              ? _stops
                              : const [],
                          lodgingOptions: _pane == _AiCandidatePane.visits
                              ? const []
                              : (lodgingForMap.isEmpty
                                  ? lodgingOptions
                                  : lodgingForMap),
                          expand: true,
                          showVisitConnectors:
                              _pane == _AiCandidatePane.visits,
                        ),
                      ),
                      Text(
                        t('centroidNote'),
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppTokens.spaceMd),
                Expanded(flex: listFlex, child: sidePanel),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact single-row actions for itinerary Step 4 (Maps / Schedule / Go Now).
class _ItineraryActionRow extends StatelessWidget {
  const _ItineraryActionRow({
    required this.t,
    required this.showMapsExternal,
    required this.onOpenMaps,
    required this.onPlanSchedule,
    required this.onGoNow,
  });

  final String Function(String) t;
  final bool showMapsExternal;
  final VoidCallback onOpenMaps;
  final VoidCallback onPlanSchedule;
  final VoidCallback onGoNow;

  ButtonStyle get _compactOutlined => OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        minimumSize: const Size(0, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
      );

  ButtonStyle get _compactFilled => FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        minimumSize: const Size(0, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
      );

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      if (showMapsExternal)
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onOpenMaps,
            style: _compactOutlined,
            icon: const Icon(Icons.open_in_new, size: 13),
            label: Text(
              t('openGoogleMapsExternalShort'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      Expanded(
        child: FilledButton.icon(
          onPressed: onPlanSchedule,
          style: _compactFilled,
          icon: const Icon(Icons.calendar_month, size: 13),
          label: Text(
            t('buildFullScheduleShort'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      Expanded(
        child: FilledButton.icon(
          onPressed: onGoNow,
          style: _compactFilled.copyWith(
            backgroundColor: const WidgetStatePropertyAll(AppTokens.aiOrange),
            foregroundColor: const WidgetStatePropertyAll(Colors.white),
          ),
          icon: const Icon(Icons.directions, size: 13),
          label: Text(
            t('aiGoNow'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    ];

    return Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          children[i],
        ],
      ],
    );
  }
}

class _AiStageHeader extends StatelessWidget {
  const _AiStageHeader({
    required this.stepNumber,
    required this.title,
    required this.subtitle,
    this.alignCenter = false,
    this.compact = false,
  });

  final int stepNumber;
  final String title;
  final String subtitle;
  final bool alignCenter;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final crossAxisAlignment =
        alignCenter ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final textAlign = alignCenter ? TextAlign.center : TextAlign.start;
    final titleStyle = compact
        ? Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: stepNumber == 1 ? AppTokens.aiOrange : AppTokens.ink,
            )
        : Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: stepNumber == 1 ? AppTokens.aiOrange : AppTokens.ink,
            );
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      children: [
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 10,
            vertical: compact ? 3 : 5,
          ),
          decoration: BoxDecoration(
            color: AppTokens.aiTeal.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppTokens.radiusXl),
            border: Border.all(color: AppTokens.aiTeal, width: 1.2),
          ),
          child: Text(
            'STEP $stepNumber / 4',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppTokens.aiTeal,
            ),
          ),
        ),
        SizedBox(height: compact ? 4 : 10),
        Text(
          title,
          textAlign: textAlign,
          maxLines: compact ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: titleStyle,
        ),
        if (!compact) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: textAlign,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTokens.aiTeal,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ],
    );
  }
}

class _AiGlassPanel extends StatelessWidget {
  const _AiGlassPanel({
    required this.child,
    this.decoration,
  });

  final Widget child;
  final BoxDecoration? decoration;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: decoration ??
          BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppTokens.radiusLg),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
      child: child,
    );
  }
}

class _AiBackdrop extends StatelessWidget {
  const _AiBackdrop({
    required this.step,
    required this.child,
  });

  final _AiStep step;
  final Widget child;

  String get _assetPath => switch (step) {
        _AiStep.prefs => 'assets/ai_mockups/screen1_prefs.jpg',
        _AiStep.city => 'assets/ai_mockups/screen2_pick_city.jpg',
        _AiStep.cards => 'assets/ai_mockups/screen3_cards.jpg',
        _AiStep.itinerary => 'assets/ai_mockups/screen4_itinerary.jpg',
      };

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Image.asset(
            _assetPath,
            fit: BoxFit.cover,
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.white.withValues(alpha: 0.84),
                AppTokens.aiCream.withValues(alpha: 0.92),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

