import 'package:flutter/material.dart';

import '../models/tokyo_area.dart';
import '../services/area_service.dart';

class AreaPickerResult {
  const AreaPickerResult({
    required this.area,
    required this.startDate,
    required this.endDate,
    this.leaveToAi = false,
  });

  final TokyoArea area;
  final DateTime startDate;
  final DateTime endDate;
  final bool leaveToAi;
}

class AreaPickerScreen extends StatefulWidget {
  const AreaPickerScreen({
    super.key,
    required this.t,
    required this.localeCode,
    required this.areaService,
    required this.onPickNGo,
  });

  final String Function(String key) t;
  final String localeCode;
  final AreaService areaService;
  final ValueChanged<AreaPickerResult> onPickNGo;

  @override
  State<AreaPickerScreen> createState() => _AreaPickerScreenState();
}

class _AreaPickerScreenState extends State<AreaPickerScreen> {
  late Future<List<TokyoArea>> _areasFuture;
  String _filter = 'all'; // all | ward | city
  String _query = '';
  TokyoArea? _selected;
  DateTimeRange? _range;
  bool _leaveAreaToAi = false;

  @override
  void initState() {
    super.initState();
    _areasFuture = widget.areaService.fetchAreas();
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final start = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    _range = DateTimeRange(start: start, end: start.add(const Duration(days: 29)));
  }

  DateTimeRange get _effectiveRange {
    if (_range != null) return _range!;
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final start = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    return DateTimeRange(start: start, end: start.add(const Duration(days: 29)));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<TokyoArea>>(
      future: _areasFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('${widget.t('loadError')}: ${snapshot.error}'));
        }
        final areas = snapshot.data ?? const <TokyoArea>[];
        final filtered = areas.where((area) {
          if (_filter == 'ward' && !area.isWard) return false;
          if (_filter == 'city' && area.isWard) return false;
          if (_query.isEmpty) return true;
          final q = _query.toLowerCase();
          return area.code.toLowerCase().contains(q) ||
              area.nameJa.contains(_query) ||
              area.nameEn.toLowerCase().contains(q) ||
              area.nameKo.contains(_query);
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(widget.t('when'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () async {
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                  initialDateRange: _effectiveRange,
                );
                if (picked != null) setState(() => _range = picked);
              },
              child: Text(
                '${_ymd(_effectiveRange.start)} → ${_ymd(_effectiveRange.end)}',
              ),
            ),
            const SizedBox(height: 16),
            Text(widget.t('where'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              widget.t('pilotAreasHint'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final code in const ['Shinjuku-ku', 'Shibuya-ku', 'Hachioji-shi'])
                  ActionChip(
                    label: Text(
                      areas
                          .firstWhere(
                            (a) => a.code == code,
                            orElse: () => TokyoArea(
                              code: code,
                              areaType: 'ward',
                              nameJa: code,
                              nameEn: code,
                              nameKo: code,
                              latitude: 0,
                              longitude: 0,
                            ),
                          )
                          .localizedName(widget.localeCode),
                    ),
                    onPressed: () {
                      final match = areas.where((a) => a.code == code).toList();
                      if (match.isEmpty) return;
                      setState(() {
                        _leaveAreaToAi = false;
                        _selected = match.first;
                      });
                    },
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(widget.t('leaveToAi')),
              value: _leaveAreaToAi,
              onChanged: (value) => setState(() => _leaveAreaToAi = value),
            ),
            if (!_leaveAreaToAi) ...[
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(widget.t('filterAll')),
                    selected: _filter == 'all',
                    onSelected: (_) => setState(() => _filter = 'all'),
                  ),
                  ChoiceChip(
                    label: Text(widget.t('filterWards')),
                    selected: _filter == 'ward',
                    onSelected: (_) => setState(() => _filter = 'ward'),
                  ),
                  ChoiceChip(
                    label: Text(widget.t('filterCities')),
                    selected: _filter == 'city',
                    onSelected: (_) => setState(() => _filter = 'city'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                decoration: InputDecoration(
                  labelText: widget.t('searchArea'),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (value) => setState(() => _query = value.trim()),
              ),
              const SizedBox(height: 8),
              ...filtered.map(
                (area) => ListTile(
                  selected: _selected?.code == area.code,
                  title: Text(area.localizedName(widget.localeCode)),
                  subtitle: Text(area.code),
                  trailing: _selected?.code == area.code
                      ? const Icon(Icons.check_circle)
                      : null,
                  onTap: () => setState(() => _selected = area),
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                final range = _effectiveRange;
                TokyoArea? area = _selected;
                if (_leaveAreaToAi) {
                  // Deterministic temporary AI stand-in: prefer Shibuya if present.
                  for (final candidate in areas) {
                    if (candidate.code == 'Shibuya-ku') {
                      area = candidate;
                      break;
                    }
                  }
                  area ??= areas.isNotEmpty ? areas.first : null;
                }
                if (area == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(widget.t('selectAreaFirst'))),
                  );
                  return;
                }
                widget.onPickNGo(
                  AreaPickerResult(
                    area: area,
                    startDate: range.start,
                    endDate: range.end,
                    leaveToAi: _leaveAreaToAi,
                  ),
                );
              },
              child: Text(widget.t('pickNGo')),
            ),
          ],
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
