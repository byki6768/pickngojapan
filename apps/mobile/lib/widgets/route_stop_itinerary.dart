import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/route_candidate.dart';
import '../theme/app_tokens.dart';

typedef RouteStopsChange = void Function(
  List<RouteStop> remaining,
  List<RouteStop> removed,
);

/// Left-rail visit order with checkboxes.
/// Header: [Select all / Deselect all] [Delete / Restore]
class RouteStopItinerary extends StatefulWidget {
  const RouteStopItinerary({
    super.key,
    required this.stops,
    required this.removedStops,
    required this.localeCode,
    required this.t,
    required this.dateFmt,
    required this.onStopsChanged,
    this.onSelectionChanged,
    this.shrinkWrap = false,
  });

  final List<RouteStop> stops;
  final List<RouteStop> removedStops;
  final String localeCode;
  final String Function(String key) t;
  final DateFormat dateFmt;
  final RouteStopsChange onStopsChanged;
  final ValueChanged<Set<String>>? onSelectionChanged;

  /// When true, list sizes to its children for an outer scroll view.
  final bool shrinkWrap;

  @override
  State<RouteStopItinerary> createState() => _RouteStopItineraryState();
}

class _RouteStopItineraryState extends State<RouteStopItinerary> {
  final Set<String> _selectedIds = {};

  List<RouteStop> get _ordered {
    final copy = [...widget.stops];
    copy.sort((a, b) {
      final byDay = a.dayIndex.compareTo(b.dayIndex);
      if (byDay != 0) return byDay;
      return a.orderInDay.compareTo(b.orderInDay);
    });
    return copy;
  }

  bool get _hasSelection => _selectedIds.isNotEmpty;

  bool get _allSelected =>
      widget.stops.isNotEmpty && _selectedIds.length == widget.stops.length;

  bool get _hasRemoved => widget.removedStops.isNotEmpty;

  @override
  void didUpdateWidget(covariant RouteStopItinerary oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = widget.stops.map((s) => s.event.id).toSet();
    _selectedIds.removeWhere((id) => !ids.contains(id));
  }

  void _emitSelection() {
    widget.onSelectionChanged?.call(Set<String>.from(_selectedIds));
  }

  void _toggle(String id, bool? value) {
    setState(() {
      if (value ?? false) {
        _selectedIds.add(id);
      } else {
        _selectedIds.remove(id);
      }
    });
    _emitSelection();
  }

  void _toggleSelectAll() {
    setState(() {
      if (_allSelected) {
        _selectedIds.clear();
      } else {
        _selectedIds
          ..clear()
          ..addAll(widget.stops.map((s) => s.event.id));
      }
    });
    _emitSelection();
  }

  void _deleteSelected() {
    if (_selectedIds.isEmpty) return;
    final removedNow =
        widget.stops.where((s) => _selectedIds.contains(s.event.id)).toList();
    final remaining =
        widget.stops.where((s) => !_selectedIds.contains(s.event.id)).toList();
    final mergedRemoved = <String, RouteStop>{
      for (final s in widget.removedStops) s.event.id: s,
      for (final s in removedNow) s.event.id: s,
    };
    setState(() => _selectedIds.clear());
    _emitSelection();
    widget.onStopsChanged(remaining, mergedRemoved.values.toList());
  }

  void _restoreRemoved() {
    if (!_hasRemoved) return;
    final byId = <String, RouteStop>{
      for (final s in widget.stops) s.event.id: s,
      for (final s in widget.removedStops) s.event.id: s,
    };
    final merged = byId.values.toList()
      ..sort((a, b) {
        final byDay = a.dayIndex.compareTo(b.dayIndex);
        if (byDay != 0) return byDay;
        return a.orderInDay.compareTo(b.orderInDay);
      });
    setState(() => _selectedIds.clear());
    _emitSelection();
    widget.onStopsChanged(merged, const []);
  }

  Future<void> _openUrl(BuildContext context, String? raw) async {
    if (raw == null || raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.t('noOfficialUrl'))),
      );
      return;
    }
    final uri = Uri.tryParse(raw);
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.t('openUrlFailed'))),
      );
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.t('openUrlFailed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t;
    final ordered = _ordered;
    final selectLabel = _allSelected ? t('deselectAll') : t('selectAll');
    final actionIsDelete = _hasSelection;
    final actionLabel = actionIsDelete ? t('deleteSelected') : t('restoreDeleted');
    // Restore must stay enabled whenever anything was deleted, even with no checks.
    final actionEnabled = actionIsDelete || _hasRemoved;

    final list = ordered.isEmpty
        ? Text(t('noStopsLeft'))
        : ListView.builder(
            padding: EdgeInsets.only(
              right: 8,
              bottom: widget.shrinkWrap ? 24 : 8,
            ),
            shrinkWrap: widget.shrinkWrap,
            physics: widget.shrinkWrap
                ? const NeverScrollableScrollPhysics()
                : const AlwaysScrollableScrollPhysics(),
            itemCount: ordered.length,
            itemBuilder: (context, index) {
              final stop = ordered[index];
              final isLast = index == ordered.length - 1;
              final url = stop.event.sourceUrl;
              final id = stop.event.id;
              final checked = _selectedIds.contains(id);
              return Column(
                children: [
                  Material(
                    color: checked ? AppTokens.selectedRow : AppTokens.surface,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 4, 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 12,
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
                          const SizedBox(width: 8),
                          Expanded(
                            child: InkWell(
                              onTap: url == null || url.isEmpty
                                  ? null
                                  : () => _openUrl(context, url),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    stop.event.localizedTitle(widget.localeCode),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    '${t('day')} ${stop.dayIndex + 1} · ${widget.dateFmt.format(stop.event.startDate)}'
                                    '${stop.event.venueNameJa == null || stop.event.venueNameJa!.isEmpty ? '' : ' · ${stop.event.venueNameJa}'}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: AppTokens.muted),
                                  ),
                                  if (url != null && url.isNotEmpty)
                                    Text(
                                      t('openOfficialPage'),
                                      style: const TextStyle(
                                        color: AppTokens.secondary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          Checkbox(
                            value: checked,
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            onChanged: (value) => _toggle(id, value),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!isLast)
                    Icon(
                      Icons.arrow_downward,
                      size: 14,
                      color: AppTokens.primary.withValues(alpha: 0.45),
                    ),
                ],
              );
            },
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: widget.shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(t('visitOrder'), style: Theme.of(context).textTheme.titleSmall),
            ),
            TextButton(
              onPressed: ordered.isEmpty && !_hasRemoved ? null : _toggleSelectAll,
              style: TextButton.styleFrom(
                foregroundColor: AppTokens.primary,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(selectLabel),
            ),
            TextButton(
              onPressed: !actionEnabled
                  ? null
                  : (actionIsDelete ? _deleteSelected : _restoreRemoved),
              style: TextButton.styleFrom(
                foregroundColor:
                    actionIsDelete ? AppTokens.error : AppTokens.success,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(actionLabel),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.shrinkWrap) list else Expanded(child: list),
      ],
    );
  }
}
