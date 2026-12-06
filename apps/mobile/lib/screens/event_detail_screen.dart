import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/event_summary.dart';

class EventDetailScreen extends StatelessWidget {
  const EventDetailScreen({
    super.key,
    required this.t,
    required this.localeCode,
    required this.event,
  });

  final String Function(String key) t;
  final String localeCode;
  final EventSummary event;

  Future<void> _openOfficial(BuildContext context) async {
    final raw = event.sourceUrl;
    if (raw == null || raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('noOfficialUrl'))),
      );
      return;
    }
    final uri = Uri.tryParse(raw);
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('openUrlFailed'))),
      );
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('openUrlFailed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat.yMMMEd(localeCode);
    final km = event.distanceMeters == null
        ? '-'
        : (event.distanceMeters! / 1000).toStringAsFixed(1);

    return Scaffold(
      appBar: AppBar(title: Text(t('eventDetail'))),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            event.localizedTitle(localeCode),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          Text('${t('when')}: ${dateFmt.format(event.startDate)} → ${dateFmt.format(event.endDate)}'),
          if (event.venueNameJa != null && event.venueNameJa!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('${t('venue')}: ${event.venueNameJa}'),
          ],
          if (event.tokyoAreaEn != null) ...[
            const SizedBox(height: 8),
            Text('${t('area')}: ${event.tokyoAreaEn}'),
          ],
          const SizedBox(height: 8),
          Text('${t('distance')}: ${km}km'),
          if (event.categoryId != null) ...[
            const SizedBox(height: 8),
            Text('${t('category')}: ${event.categoryId}'),
          ],
          const SizedBox(height: 8),
          Text(
            event.isParticipatory ? t('participatoryYes') : t('participatoryNo'),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => _openOfficial(context),
            icon: const Icon(Icons.open_in_new),
            label: Text(t('openOfficialPage')),
          ),
          const SizedBox(height: 12),
          Text(
            t('officialSourceNote'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
