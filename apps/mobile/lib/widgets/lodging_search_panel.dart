import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/route_candidate.dart';
import '../theme/app_tokens.dart';

/// Right-rail lodging checklist (mirror of visit itinerary UX).
class LodgingSearchPanel extends StatefulWidget {
  const LodgingSearchPanel({
    super.key,
    required this.options,
    required this.t,
    required this.selectedIds,
    required this.onSelectionChanged,
  });

  final List<LodgingOption> options;
  final String Function(String key) t;
  final Set<String> selectedIds;
  final ValueChanged<Set<String>> onSelectionChanged;

  @override
  State<LodgingSearchPanel> createState() => _LodgingSearchPanelState();
}

class _LodgingSearchPanelState extends State<LodgingSearchPanel> {
  bool get _allSelected =>
      widget.options.isNotEmpty &&
      widget.selectedIds.length == widget.options.length;

  void _toggle(String id, bool? value) {
    final next = Set<String>.from(widget.selectedIds);
    if (value ?? false) {
      next.add(id);
    } else {
      next.remove(id);
    }
    widget.onSelectionChanged(next);
  }

  void _toggleSelectAll() {
    if (_allSelected) {
      widget.onSelectionChanged({});
    } else {
      widget.onSelectionChanged({for (final o in widget.options) o.id});
    }
  }

  Future<void> _openSearch(BuildContext context, LodgingOption option) async {
    final uri = Uri.tryParse(option.searchUrl);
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(t('lodgingList'), style: Theme.of(context).textTheme.titleSmall),
            ),
            TextButton(
              onPressed: widget.options.isEmpty ? null : _toggleSelectAll,
              style: TextButton.styleFrom(
                foregroundColor: AppTokens.primary,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(_allSelected ? t('deselectAll') : t('selectAll')),
            ),
          ],
        ),
        Text(
          t('lodgingGuide'),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTokens.muted),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: widget.options.isEmpty
              ? Text(t('noLodgingOptions'))
              : ListView.separated(
                  itemCount: widget.options.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (context, index) {
                    final option = widget.options[index];
                    final checked = widget.selectedIds.contains(option.id);
                    return Material(
                      color: checked ? AppTokens.selectedRow : AppTokens.surface,
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 6, 4, 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: AppTokens.lodgingMarker,
                              child: Text(
                                'H${index + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: InkWell(
                                onTap: () => _openSearch(context, option),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${t(option.titleKey)} · ${option.areaLabel}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(fontWeight: FontWeight.w600),
                                    ),
                                    Text(
                                      option.guideNote,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: AppTokens.muted),
                                    ),
                                    Text(
                                      t('openLodgingSearch'),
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
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              onChanged: (v) => _toggle(option.id, v),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
