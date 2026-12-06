import 'package:flutter/material.dart';

import '../config/supabase_config.dart';

class SystemStatusScreen extends StatelessWidget {
  const SystemStatusScreen({
    super.key,
    required this.t,
    this.activeSources = 0,
    this.totalEvents = 0,
  });

  final String Function(String key) t;
  final int activeSources;
  final int totalEvents;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('appName'))),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t('languageToggle')),
            const SizedBox(height: 12),
            Text('Active sources: $activeSources'),
            Text('Total events: $totalEvents'),
            const SizedBox(height: 12),
            Text('API: ${SupabaseConfig.projectUrl}'),
            Text(
              SupabaseConfig.hasAnonKey
                  ? 'Connected (anon key provided)'
                  : 'URL configured — anon key not set yet',
            ),
          ],
        ),
      ),
    );
  }
}
