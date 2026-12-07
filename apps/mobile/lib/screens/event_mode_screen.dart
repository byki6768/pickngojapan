import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../layout/breakpoints.dart';
import '../layout/responsive_page.dart';
import '../models/tokyo_area.dart';
import '../theme/app_tokens.dart';

/// Post Pick-N-Go gate: choose All vs Participatory (docs/05 §2.3).
class EventModeScreen extends StatelessWidget {
  const EventModeScreen({
    super.key,
    required this.t,
    required this.localeCode,
    required this.areas,
    required this.startDate,
    required this.endDate,
    required this.onViewAll,
    required this.onViewParticipatory,
    required this.onGoToAnotherCity,
  });

  final String Function(String key) t;
  final String localeCode;
  final List<TokyoArea> areas;
  final DateTime startDate;
  final DateTime endDate;
  final VoidCallback onViewAll;
  final VoidCallback onViewParticipatory;
  final VoidCallback onGoToAnotherCity;

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat.yMMMd(localeCode);
    final kind = AppBreakpoints.ofContext(context);
    final buttons = [
      _ModeCard(
        title: t('viewAllEvents'),
        subtitle: t('viewAllEventsHint'),
        icon: Icons.event_note_outlined,
        onPressed: onViewAll,
      ),
      _ModeCard(
        title: t('viewParticipatoryEvents'),
        subtitle: t('viewParticipatoryEventsHint'),
        icon: Icons.groups_outlined,
        accent: true,
        onPressed: onViewParticipatory,
      ),
    ];

    return ResponsivePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('eventsReadyTitle'), style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: AppTokens.spaceSm),
          Text(
            '${TokyoArea.formatNames(areas, localeCode)} · '
            '${dateFmt.format(startDate)} → ${dateFmt.format(endDate)} · 10km',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTokens.muted),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Text(
            t('aiStandInNotice'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTokens.muted),
          ),
          const SizedBox(height: AppTokens.spaceLg),
          if (kind == AppLayoutKind.mobilePortrait) ...[
            buttons[0],
            const SizedBox(height: AppTokens.spaceMd),
            buttons[1],
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: buttons[0]),
                SizedBox(
                  width: kind == AppLayoutKind.desktop
                      ? AppTokens.spaceLg
                      : AppTokens.spaceMd,
                ),
                Expanded(child: buttons[1]),
              ],
            ),
          const SizedBox(height: AppTokens.spaceLg),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton(
              onPressed: onGoToAnotherCity,
              child: Text(t('goToAnotherCity')),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onPressed,
    this.accent = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onPressed;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 36,
                color: accent ? AppTokens.accent : AppTokens.primary,
              ),
              const SizedBox(height: AppTokens.spaceMd),
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppTokens.spaceSm),
              Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: AppTokens.spaceMd),
              FilledButton(
                onPressed: onPressed,
                style: accent
                    ? null
                    : FilledButton.styleFrom(
                        backgroundColor: AppTokens.primary,
                      ),
                child: Text(title),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
