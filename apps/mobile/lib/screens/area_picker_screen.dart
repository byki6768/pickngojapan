import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';
import '../layout/responsive_page.dart';
import '../models/event_taxonomy.dart';
import '../models/tokyo_area.dart';
import '../services/area_service.dart';
import '../theme/app_tokens.dart';
import '../widgets/yellow_outline_field.dart';

class AreaPickerResult {
  const AreaPickerResult({
    required this.areas,
    required this.startDate,
    required this.endDate,
    this.leaveAreaToAi = false,
    this.leaveInterestToAi = false,
    this.interestQuery = '',
    this.categoryIds = const [],
  });

  final List<TokyoArea> areas;
  final DateTime startDate;
  final DateTime endDate;
  final bool leaveAreaToAi;
  final bool leaveInterestToAi;
  final String interestQuery;
  final List<String> categoryIds;

  TokyoArea get primaryArea => areas.first;
}

class AreaPickerScreen extends StatefulWidget {
  const AreaPickerScreen({
    super.key,
    required this.t,
    required this.localeCode,
    required this.areaService,
    required this.onPickNGo,
    this.initialLeaveAreaToAi = false,
    this.initialLeaveInterestToAi = false,
    this.autoSubmitAi = false,
  });

  final String Function(String key) t;
  final String localeCode;
  final AreaService areaService;
  final ValueChanged<AreaPickerResult> onPickNGo;

  /// When true (AI lobby path), pre-check "leave area to AI".
  final bool initialLeaveAreaToAi;
  final bool initialLeaveInterestToAi;

  /// Immediately submit once areas + counts load (AI lobby).
  final bool autoSubmitAi;

  @override
  State<AreaPickerScreen> createState() => _AreaPickerScreenState();
}

class _AreaPickerScreenState extends State<AreaPickerScreen> {
  late Future<_AreaPickerData> _dataFuture;
  AreaPickerScope _scope = AreaPickerScope.all;
  String _query = '';
  final Set<String> _selectedCodes = {};
  DateTimeRange? _range;
  late bool _leaveAreaToAi;
  late bool _leaveInterestToAi;
  final _interestController = TextEditingController();
  final _areaScrollController = ScrollController();
  final Set<String> _uxBuckets = {};
  bool _didAutoSubmit = false;

  /// Material desktop default scrollbar thickness is 8; show 2× for the area list.
  static const double _areaScrollbarThickness = 16;

  static const List<AreaPickerScope> _scopeChips = [
    AreaPickerScope.all,
    AreaPickerScope.tokyoAll,
    AreaPickerScope.tokyoWards,
    AreaPickerScope.tokyoCities,
    AreaPickerScope.kanagawaAll,
    AreaPickerScope.kanagawaCities,
    AreaPickerScope.chibaAll,
    AreaPickerScope.chibaCities,
    AreaPickerScope.saitamaAll,
    AreaPickerScope.saitamaCities,
  ];

  @override
  void initState() {
    super.initState();
    _leaveAreaToAi = widget.initialLeaveAreaToAi;
    _leaveInterestToAi = widget.initialLeaveInterestToAi;
    _range = _defaultRange();
    _dataFuture = _load();
  }

  Future<_AreaPickerData> _load() async {
    final areas = await widget.areaService.fetchAreas();
    final counts = await widget.areaService.fetchActiveEventCounts();
    return _AreaPickerData(areas: areas, eventCounts: counts);
  }

  /// Tomorrow through 7 calendar days (inclusive).
  static DateTimeRange _defaultRange() {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final start = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    return DateTimeRange(start: start, end: start.add(const Duration(days: 6)));
  }

  @override
  void dispose() {
    _interestController.dispose();
    _areaScrollController.dispose();
    super.dispose();
  }

  DateTimeRange get _effectiveRange => _range ?? _defaultRange();

  void _applyScope(AreaPickerScope scope, List<TokyoArea> areas) {
    setState(() {
      _leaveAreaToAi = false;
      _scope = scope;
      _selectedCodes
        ..clear()
        ..addAll(scope.matchingAreas(areas).map((a) => a.code));
    });
  }

  void _toggleCode(String code, {required bool selected}) {
    setState(() {
      _leaveAreaToAi = false;
      if (selected) {
        _selectedCodes.add(code);
      } else {
        _selectedCodes.remove(code);
      }
    });
  }

  /// Deterministic stand-in for Gemini area pick: richest event coverage first.
  List<TokyoArea> _resolveAiAreas(
    List<TokyoArea> areas,
    Map<String, int> counts,
  ) {
    if (areas.isEmpty) return const [];
    final ranked = [...areas]
      ..sort((a, b) {
        final cmp = (counts[b.code] ?? 0).compareTo(counts[a.code] ?? 0);
        if (cmp != 0) return cmp;
        return a.code.compareTo(b.code);
      });
    final withEvents = ranked.where((a) => (counts[a.code] ?? 0) > 0).toList();
    if (withEvents.isNotEmpty) return [withEvents.first];
    return [ranked.first];
  }

  void _submit(List<TokyoArea> areas, Map<String, int> counts) {
    final range = _effectiveRange;
    final chosen = _leaveAreaToAi
        ? _resolveAiAreas(areas, counts)
        : areas.where((a) => _selectedCodes.contains(a.code)).toList();
    if (chosen.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.t('selectAreaFirst'))),
      );
      return;
    }
    widget.onPickNGo(
      AreaPickerResult(
        areas: chosen,
        startDate: range.start,
        endDate: range.end,
        leaveAreaToAi: _leaveAreaToAi,
        leaveInterestToAi: _leaveInterestToAi,
        interestQuery: _leaveInterestToAi ? '' : _interestController.text.trim(),
        categoryIds: _uxBuckets.toList(),
      ),
    );
  }

  int _sumCounts(Iterable<TokyoArea> areas, Map<String, int> counts) {
    var total = 0;
    for (final a in areas) {
      total += counts[a.code] ?? 0;
    }
    return total;
  }

  List<TokyoArea> _pillsForScope(List<TokyoArea> areas) {
    final scoped = _scope.matchingAreas(areas);
    return scoped.where((a) {
      if (!a.pickerVisible) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return a.code.toLowerCase().contains(q) ||
          a.nameJa.contains(_query) ||
          a.nameEn.toLowerCase().contains(q) ||
          a.nameKo.contains(_query);
    }).toList();
  }

  List<_AreaGroup> _groupsForPills(List<TokyoArea> pills) {
    final groups = <_AreaGroup>[];

    void addGroup(String titleKey, Iterable<TokyoArea> items) {
      final list = items.toList()
        ..sort((a, b) => a
            .localizedName(widget.localeCode)
            .compareTo(b.localizedName(widget.localeCode)));
      if (list.isEmpty) return;
      groups.add(_AreaGroup(titleKey: titleKey, areas: list));
    }

    switch (_scope) {
      case AreaPickerScope.all:
        addGroup(
          'groupTokyoWards',
          pills.where((a) => a.prefectureCode == 'TOKYO' && a.isWard),
        );
        addGroup(
          'groupTokyoCities',
          pills.where((a) => a.prefectureCode == 'TOKYO' && a.isCity),
        );
        addGroup(
          'groupKanagawa',
          pills.where((a) => a.prefectureCode == 'KANAGAWA'),
        );
        addGroup(
          'groupChiba',
          pills.where((a) => a.prefectureCode == 'CHIBA'),
        );
        addGroup(
          'groupSaitama',
          pills.where((a) => a.prefectureCode == 'SAITAMA'),
        );
      case AreaPickerScope.tokyoAll:
        addGroup(
          'groupTokyoWards',
          pills.where((a) => a.isWard),
        );
        addGroup(
          'groupTokyoCities',
          pills.where((a) => a.isCity),
        );
      case AreaPickerScope.tokyoWards:
        addGroup('groupTokyoWards', pills);
      case AreaPickerScope.tokyoCities:
        addGroup('groupTokyoCities', pills);
      case AreaPickerScope.kanagawaAll:
      case AreaPickerScope.kanagawaCities:
        addGroup('groupKanagawa', pills);
      case AreaPickerScope.chibaAll:
      case AreaPickerScope.chibaCities:
        addGroup('groupChiba', pills);
      case AreaPickerScope.saitamaAll:
      case AreaPickerScope.saitamaCities:
        addGroup('groupSaitama', pills);
    }
    return groups;
  }

  String _groupEventsLabel(String titleKey, int total) {
    final title = widget.t(titleKey);
    return switch (widget.localeCode) {
      'en' => '$title events $total',
      'ko' => '$title 이벤트 $total개',
      _ => '$title イベント ${total}件',
    };
  }

  Widget _areaPill(TokyoArea area, Map<String, int> counts) {
    final selected = _selectedCodes.contains(area.code);
    final n = counts[area.code] ?? 0;
    final name = area.localizedName(widget.localeCode);
    // ~1/2 of default FilterChip height/padding while keeping taps usable.
    return Material(
      color: selected ? AppTokens.selectedRow : AppTokens.surface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppTokens.primary : const Color(0xFF9AA6AD),
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => _toggleCode(area.code, selected: !selected),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          child: Text.rich(
            TextSpan(
              style: TextStyle(
                fontSize: 10,
                height: 1.1,
                color: selected ? AppTokens.primary : AppTokens.ink,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
              children: [
                TextSpan(text: name),
                TextSpan(
                  text: ' $n',
                  style: const TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dateRangeField() {
    return YellowOutlineField.framed(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          onTap: () async {
            final picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 365)),
              initialDateRange: _effectiveRange,
            );
            if (picked != null) setState(() => _range = picked);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${_ymd(_effectiveRange.start)} → ${_ymd(_effectiveRange.end)}',
                style: const TextStyle(
                  color: AppTokens.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _areaSearchField() {
    return TextField(
      decoration: YellowOutlineField.decoration(labelText: widget.t('searchArea')),
      onChanged: (value) => setState(() => _query = value.trim()),
    );
  }

  List<Widget> _whereChrome(
    List<TokyoArea> areas,
    Map<String, int> counts,
  ) {
    final popular = [...areas.where((a) => a.pickerVisible)]
      ..sort((a, b) => (counts[b.code] ?? 0).compareTo(counts[a.code] ?? 0));
    final quickCodes = popular
        .where((a) => (counts[a.code] ?? 0) > 0)
        .take(8)
        .map((a) => a.code)
        .toList();

    return [
      Text(widget.t('where'), style: Theme.of(context).textTheme.titleMedium),
      Text(widget.t('kantoAreasHint'), style: Theme.of(context).textTheme.bodySmall),
      Text(
        widget.t('multiAreaHint'),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTokens.muted),
      ),
      const SizedBox(height: AppTokens.spaceXs),
      if (quickCodes.isNotEmpty) ...[
        Text(widget.t('popularAreas'), style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: AppTokens.spaceXs),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final code in quickCodes)
              FilterChip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  areas
                      .firstWhere((a) => a.code == code)
                      .localizedName(widget.localeCode),
                ),
                selected: _selectedCodes.contains(code),
                onSelected: (selected) => _toggleCode(code, selected: selected),
              ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceXs),
      ],
      if (_selectedCodes.isNotEmpty)
        Text(
          '${widget.t('selectedAreasCount')}: ${_selectedCodes.length}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(widget.t('leaveToAi')),
        subtitle: Text(
          widget.t('leaveAreaToAiHint'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        value: _leaveAreaToAi,
        onChanged: (value) => setState(() {
          _leaveAreaToAi = value;
          if (value) _selectedCodes.clear();
        }),
      ),
      if (!_leaveAreaToAi) ...[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final scope in _scopeChips)
              ChoiceChip(
                visualDensity: VisualDensity.compact,
                label: Text(widget.t(scope.l10nKey)),
                selected: _scope == scope,
                onSelected: (_) => _applyScope(scope, areas),
              ),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _selectedCodes.clear()),
            child: Text(widget.t('clearAreaSelection')),
          ),
        ),
      ],
    ];
  }

  Widget _pillGroupsPane(List<TokyoArea> areas, Map<String, int> counts) {
    final pills = _pillsForScope(areas);
    final groups = _groupsForPills(pills);
    final children = <Widget>[];
    for (final group in groups) {
      final groupTotal = _sumCounts(group.areas, counts);
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: Text(
            _groupEventsLabel(group.titleKey, groupTotal),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      );
      children.add(
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            alignment: WrapAlignment.start,
            children: [
              for (final area in group.areas) _areaPill(area, counts),
            ],
          ),
        ),
      );
    }
    if (children.isEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            widget.t('noEventsInAreaYet'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTokens.muted,
                ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTokens.surface,
        border: Border.all(color: const Color(0xFF9AA6AD)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ScrollConfiguration(
              behavior:
                  ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: ListView(
                controller: _areaScrollController,
                primary: false,
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
                physics: const AlwaysScrollableScrollPhysics(),
                children: children,
              ),
            ),
          ),
          Material(
            color: const Color(0xFFD7DEE2),
            child: SizedBox(
              width: _areaScrollbarThickness,
              child: _AreaListScrollRail(
                controller: _areaScrollController,
                thickness: _areaScrollbarThickness,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _whenWhere(
    List<TokyoArea> areas,
    Map<String, int> counts, {
    required bool expandList,
  }) {
    final list = !_leaveAreaToAi ? _pillGroupsPane(areas, counts) : null;
    final pinnedTop = <Widget>[
      Text(widget.t('stepExplore'), style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: AppTokens.spaceXs),
      Text(
        widget.t('aiStandInNotice'),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTokens.muted),
      ),
      const SizedBox(height: AppTokens.spaceMd),
      Text(widget.t('when'), style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: AppTokens.spaceXs),
      _dateRangeField(),
      const SizedBox(height: AppTokens.spaceMd),
    ];
    final whereChrome = _whereChrome(areas, counts);
    final search = !_leaveAreaToAi
        ? <Widget>[
            _areaSearchField(),
            const SizedBox(height: AppTokens.spaceXs),
          ]
        : const <Widget>[];

    if (expandList) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...pinnedTop,
          Flexible(
            flex: 2,
            child: ScrollConfiguration(
              behavior:
                  ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: ListView(
                padding: EdgeInsets.zero,
                primary: false,
                children: whereChrome,
              ),
            ),
          ),
          ...search,
          if (list != null) ...[
            const SizedBox(height: AppTokens.spaceXs),
            Flexible(flex: 5, child: list),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...pinnedTop,
        ...whereChrome,
        ...search,
        if (list != null) ...[
          const SizedBox(height: AppTokens.spaceXs),
          SizedBox(height: 320, child: list),
        ],
      ],
    );
  }

  Widget _interestField() {
    return TextField(
      controller: _interestController,
      enabled: !_leaveInterestToAi,
      decoration: YellowOutlineField.decoration(
        labelText: widget.t('interestHint'),
        enabled: !_leaveInterestToAi,
      ),
    );
  }

  Widget _what({required bool pinButtonBottom, required VoidCallback onPick}) {
    final interestBody = <Widget>[
      Text(widget.t('whatInterest'), style: Theme.of(context).textTheme.titleMedium),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(widget.t('leaveToAi')),
        value: _leaveInterestToAi,
        onChanged: (v) => setState(() {
          _leaveInterestToAi = v;
          if (v) {
            _interestController.clear();
          }
        }),
      ),
      Text(widget.t('category'), style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: AppTokens.spaceXs),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final id in EventTaxonomy.uxBucketIds)
            FilterChip(
              visualDensity: VisualDensity.compact,
              label: Text(widget.t(EventTaxonomy.uxLabelKey(id))),
              selected: _uxBuckets.contains(id),
              onSelected: (selected) {
                setState(() {
                  if (selected) {
                    _uxBuckets.add(id);
                    _leaveInterestToAi = false;
                  } else {
                    _uxBuckets.remove(id);
                  }
                });
              },
            ),
        ],
      ),
    ];

    if (pinButtonBottom) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: interestBody,
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          // Keep keyword field pinned above CTA so it never scrolls away.
          _interestField(),
          const SizedBox(height: AppTokens.spaceMd),
          FilledButton(onPressed: onPick, child: Text(widget.t('pickNGo'))),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...interestBody,
        const SizedBox(height: AppTokens.spaceSm),
        _interestField(),
        const SizedBox(height: AppTokens.spaceLg),
        FilledButton(onPressed: onPick, child: Text(widget.t('pickNGo'))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_AreaPickerData>(
      future: _dataFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('${widget.t('loadError')}: ${snapshot.error}'));
        }
        final data = snapshot.data!;
        final areas = data.areas;
        final counts = data.eventCounts;

        if (widget.autoSubmitAi && !_didAutoSubmit && areas.isNotEmpty) {
          _didAutoSubmit = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _submit(areas, counts);
          });
        }

        final kind = AppBreakpoints.ofContext(context);

        if (kind == AppLayoutKind.mobilePortrait) {
          return ResponsivePage(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _whenWhere(areas, counts, expandList: false),
                const SizedBox(height: AppTokens.spaceMd),
                _what(pinButtonBottom: false, onPick: () => _submit(areas, counts)),
              ],
            ),
          );
        }

        return Padding(
          padding: EdgeInsets.all(
            kind == AppLayoutKind.desktop ? AppTokens.spaceLg : AppTokens.spaceMd,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: kind == AppLayoutKind.desktop ? 58 : 55,
                child: _whenWhere(areas, counts, expandList: true),
              ),
              const SizedBox(width: AppTokens.spaceLg),
              Expanded(
                flex: kind == AppLayoutKind.desktop ? 42 : 45,
                child: _what(
                  pinButtonBottom: true,
                  onPick: () => _submit(areas, counts),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _ymd(DateTime value) {
    final y = value.year.toString().padLeft(4, '0');
    final m = value.month.toString().padLeft(2, '0');
    final d = value.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

class _AreaGroup {
  const _AreaGroup({required this.titleKey, required this.areas});

  final String titleKey;
  final List<TokyoArea> areas;
}

class _AreaPickerData {
  const _AreaPickerData({required this.areas, required this.eventCounts});

  final List<TokyoArea> areas;
  final Map<String, int> eventCounts;
}

/// Always-visible vertical scroll rail for the area pill list (Flutter web safe).
class _AreaListScrollRail extends StatefulWidget {
  const _AreaListScrollRail({
    required this.controller,
    required this.thickness,
  });

  final ScrollController controller;
  final double thickness;

  @override
  State<_AreaListScrollRail> createState() => _AreaListScrollRailState();
}

class _AreaListScrollRailState extends State<_AreaListScrollRail> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant _AreaListScrollRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (mounted) setState(() {});
  }

  void _jumpTo(Offset local, double trackHeight) {
    final c = widget.controller;
    if (!c.hasClients || trackHeight <= 0) return;
    final position = c.position;
    final max = position.maxScrollExtent;
    if (max <= 0) return;
    final metrics = position;
    final viewport = metrics.viewportDimension;
    final content = max + viewport;
    final thumbHeight =
        (viewport / content * trackHeight).clamp(48.0, trackHeight);
    final travel = trackHeight - thumbHeight;
    if (travel <= 0) return;
    final y = (local.dy - thumbHeight / 2).clamp(0.0, travel);
    c.jumpTo(max * (y / travel));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final trackHeight = constraints.maxHeight;
        final c = widget.controller;
        var thumbTop = 0.0;
        var thumbHeight = trackHeight;
        if (c.hasClients && trackHeight > 0) {
          final position = c.position;
          final max = position.maxScrollExtent;
          final viewport = position.viewportDimension;
          final content = max + viewport;
          if (content > 0 && max > 0) {
            thumbHeight =
                (viewport / content * trackHeight).clamp(48.0, trackHeight);
            final travel = trackHeight - thumbHeight;
            thumbTop = travel <= 0 ? 0.0 : (position.pixels / max) * travel;
          }
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _jumpTo(d.localPosition, trackHeight),
          onVerticalDragUpdate: (d) => _jumpTo(d.localPosition, trackHeight),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFD7DEE2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF9AA6AD)),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: thumbTop,
                  left: 1,
                  right: 1,
                  height: thumbHeight,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppTokens.primary,
                      borderRadius: BorderRadius.all(Radius.circular(7)),
                    ),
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
