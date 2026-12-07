import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_locale_controller.dart';
import '../models/event_summary.dart';
import '../models/event_taxonomy.dart';
import '../widgets/language_menu.dart';
import '../widgets/lobby_home_button.dart';

class EventDetailScreen extends StatelessWidget {
  const EventDetailScreen({
    super.key,
    required this.localeController,
    required this.event,
  });

  final AppLocaleController localeController;
  final EventSummary event;

  Future<void> _openOfficial(BuildContext context, String Function(String) t) async {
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
    return ListenableBuilder(
      listenable: localeController,
      builder: (context, _) {
        final t = localeController.t;
        final localeCode = localeController.code;
        final dateFmt = DateFormat.yMMMEd(localeCode);
        final km = event.distanceMeters == null
            ? '-'
            : (event.distanceMeters! / 1000).toStringAsFixed(1);

        // Official Japanese title is canonical; translated title only after locale switch.
        final title = event.localizedTitle(localeCode);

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
            title: Text(t('eventDetail')),
            actions: [
              LanguageMenu(
                localeCode: localeCode,
                onSelected: localeController.setLocale,
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              if (localeCode != 'ja' && event.titleJa.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  event.titleJa,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.black54,
                      ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                '${t('when')}: ${dateFmt.format(event.startDate)} → ${dateFmt.format(event.endDate)}',
              ),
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
                Text(
                  '${t('category')}: ${t(EventTaxonomy.displayLabelKey(event.categoryId))}',
                ),
              ],
              const SizedBox(height: 8),
              Text(
                event.isParticipatory ? t('participatoryYes') : t('participatoryNo'),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: () => _openOfficial(context, t),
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
      },
    );
  }
}
